import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:audio_service/audio_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../models/playlist_model.dart';
import '../services/appearance_settings.dart';
import '../services/library_filter_settings.dart';
import '../services/youtube_download_service.dart';
import '../services/audio_handler.dart';
import '../services/audio_service_instance.dart';
import '../servicios/servicio_actualizador.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_motion.dart';
import '../theme/lumina_shapes.dart';
import 'create_playlist_screen.dart';
import 'add_songs_screen.dart';
import 'full_player_screen.dart';
import 'youtube_download_screen.dart';
import '../widgets/queue_bottom_sheet.dart';
import '../widgets/cached_artwork.dart';
import '../widgets/dialogo_actualizacion.dart';
import '../widgets/crossfade_settings_sheet.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/library_filter_sheets.dart';
import '../widgets/lumina_mini_player.dart';


/// Widget que mantiene el estado de cada pestaña mientras proporciona
/// una transición de desvanecimiento suave y fluida al cambiar de pestaña.
class FadeIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: LuminaMotion.standardSet.medium,
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: LuminaMotion.standardSet.emphasized,
    );
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(FadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      final motion = LuminaMotion.of(context);
      final duration = LuminaMotion.resolve(context, motion.medium);
      if (duration == Duration.zero) {
        _controller.value = 1.0;
      } else {
        _controller.duration = duration;
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: IndexedStack(
        index: widget.index,
        children: widget.children,
      ),
    );
  }
}

/// Página principal de la app. Contiene la biblioteca, favoritos,
/// listas de reproducción y ajustes.
class MusicLibraryPage extends StatefulWidget {
  final ThemeMode themeMode;
  final Function(bool) onThemeChanged;
  const MusicLibraryPage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  @override
  State<MusicLibraryPage> createState() => _MusicLibraryPageState();
}

class _MusicLibraryPageState extends State<MusicLibraryPage> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  int _selectedIndex = 0;
  final List<SongModel> _allRawSongs = [];
  final Map<String, int> _detectedFolders = {};
  final List<SongModel> _songs = [];
  List<SongModel> _cachedFilteredSongs = const [];
  List<SongModel> _cachedFavoriteSongs = const [];
  List<PlaylistModelCustom> _cachedFilteredPlaylists = const [];
  final Set<int> _favoriteIds = {};
  final Set<int> _hiddenSongIds = {};
  final List<PlaylistModelCustom> _playlists = [];
  PlaylistModelCustom? _selectedPlaylist;
  bool _isLoading = true;
  bool _permissionDenied = false;
  bool _permissionPermanentlyDenied = false;
  String _librarySearchQuery = "";
  String _favoritesSearchQuery = "";
  String _playlistSearchQuery = "";
  Timer? _searchDebounce;
  final TextEditingController _librarySearchController =
      TextEditingController();
  final TextEditingController _favoritesSearchController =
      TextEditingController();
  final TextEditingController _playlistSearchController =
      TextEditingController();
  RecentAddedFilter _recentFilter = RecentAddedFilter.all;
  final Map<int, Map<String, String>> _customMetadata = {};
  String _versionActual = '1.0.0';
  bool _comprobandoActualizacion = false;

  @override
  void initState() {
    super.initState();
    // EJECUCIÓN SEGURA: Esperamos a que la Activity esté vinculada y cargamos
    // primero las canciones ocultas antes de playlists/biblioteca para evitar
    // condiciones de carrera.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        _initializeLibraryData().catchError((Object e, StackTrace s) {
          debugPrint('Error inicializando biblioteca: $e\n$s');
        }),
      );
    });
  }

  Future<void> _initializeLibraryData() async {
    await _loadHiddenSongs();
    await Future.wait([
      _loadFavorites(),
      _loadPlaylists(),
      _loadCustomMetadata(),
    ]);
    await _requestPermissions();
    unawaited(
      _comprobarActualizacionesAlInicio().catchError((Object e, StackTrace s) {
        debugPrint('Error comprobando actualizaciones al inicio: $e\n$s');
      }),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _librarySearchController.dispose();
    _favoritesSearchController.dispose();
    _playlistSearchController.dispose();
    super.dispose();
  }

  void _scheduleSearchUpdate(VoidCallback applyQuery) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(LuminaMotion.standardSet.short, () {
      if (!mounted) return;
      setState(applyQuery);
    });
  }

  Future<void> _comprobarActualizacionesAlInicio() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _versionActual = packageInfo.version;
        });
      }
      final info = await ServicioActualizador.verificarActualizacion(forzar: false);
      if (info != null && info.hayNuevaVersion && mounted) {
        await DialogoActualizacion.mostrar(context, info: info);
      }
    } catch (e) {
      debugPrint('Error comprobando actualizaciones al inicio: $e');
    }
  }

  Future<void> _verificarActualizacionManual() async {
    if (_comprobandoActualizacion) return;
    setState(() => _comprobandoActualizacion = true);

    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              'Buscando actualizaciones en GitHub...',
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        backgroundColor: colors.surfaceElevated,
        duration: motion.toastShort,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(shapes.card),
          side: BorderSide(color: colors.hairline),
        ),
      ),
    );

    try {
      final info = await ServicioActualizador.verificarActualizacion(
        forzar: true,
      );
      if (!mounted) return;

      setState(() => _comprobandoActualizacion = false);

      if (info != null && info.hayNuevaVersion) {
        await DialogoActualizacion.mostrar(context, info: info);
      } else {
        scaffoldMessenger.hideCurrentSnackBar();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: colors.accent, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Lumina Player está en su versión más reciente (v$_versionActual)',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: colors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(shapes.card),
              side: BorderSide(color: colors.hairline),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _comprobandoActualizacion = false);
      scaffoldMessenger.hideCurrentSnackBar();
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(
            'No se pudo verificar: $e',
            style: textTheme.bodyMedium?.copyWith(color: colors.onError),
          ),
          backgroundColor: colors.error,
        ),
      );
    }
  }

  Future<void> _requestPermissions() async {
    try {
      // 1. Pedir permisos de audio y almacenamiento
      final status = await [Permission.audio, Permission.storage].request();

      // 2. Pedir notificaciones
      await Permission.notification.request();

      final hasAudioPermission = status[Permission.audio]?.isGranted ?? false;
      final hasStoragePermission =
          status[Permission.storage]?.isGranted ?? false;

      if (hasAudioPermission || hasStoragePermission) {
        if (mounted) {
          setState(() {
            _permissionDenied = false;
            _permissionPermanentlyDenied = false;
          });
        }
        await _loadSongs();
      } else {
        final permanentlyDenied =
            (status[Permission.audio]?.isPermanentlyDenied ?? false) ||
            (status[Permission.storage]?.isPermanentlyDenied ?? false);
        if (mounted) {
          setState(() {
            _permissionDenied = true;
            _permissionPermanentlyDenied = permanentlyDenied;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error en permisos: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSongs() async {
    try {
      await _loadHiddenSongs();
      final songs = await _audioQuery.querySongs(
        sortType: null,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );
      if (mounted) {
        setState(() {
          _allRawSongs
            ..clear()
            ..addAll(songs);
          _detectedFolders.clear();
          for (final song in songs) {
            if (song.isMusic == true) {
              final folder = LibraryFilterSettings.extractFolderPath(song.data);
              _detectedFolders[folder] = (_detectedFolders[folder] ?? 0) + 1;
            }
          }
          _recomputeLibrarySongs();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Aplica los filtros de duración mínima, tonos del sistema, lista negra de
  /// carpetas y ordenamiento seleccionado sobre [_allRawSongs].
  void _recomputeLibrarySongs() {
    final filterSettings = LibraryFilterSettings.instance;
    final filtered = _allRawSongs
        .where((song) => filterSettings.shouldIncludeSong(song, _hiddenSongIds))
        .toList();

    final sortOption = filterSettings.sortOption.value;
    filtered.sort((a, b) {
      return switch (sortOption) {
        SongSortOption.titleAsc => _getSongTitle(a)
            .toLowerCase()
            .compareTo(_getSongTitle(b).toLowerCase()),
        SongSortOption.titleDesc => _getSongTitle(b)
            .toLowerCase()
            .compareTo(_getSongTitle(a).toLowerCase()),
        SongSortOption.artistAsc => () {
            final cmp = _getSongArtist(a)
                .toLowerCase()
                .compareTo(_getSongArtist(b).toLowerCase());
            if (cmp != 0) return cmp;
            return _getSongTitle(a)
                .toLowerCase()
                .compareTo(_getSongTitle(b).toLowerCase());
          }(),
        SongSortOption.dateAddedDesc => () {
            final da = LibraryFilterSettings.resolveSongDate(a)
                    ?.millisecondsSinceEpoch ??
                0;
            final db = LibraryFilterSettings.resolveSongDate(b)
                    ?.millisecondsSinceEpoch ??
                0;
            final cmp = db.compareTo(da);
            if (cmp != 0) return cmp;
            return _getSongTitle(a)
                .toLowerCase()
                .compareTo(_getSongTitle(b).toLowerCase());
          }(),
        SongSortOption.dateAddedAsc => () {
            final da = LibraryFilterSettings.resolveSongDate(a)
                    ?.millisecondsSinceEpoch ??
                0;
            final db = LibraryFilterSettings.resolveSongDate(b)
                    ?.millisecondsSinceEpoch ??
                0;
            final cmp = da.compareTo(db);
            if (cmp != 0) return cmp;
            return _getSongTitle(a)
                .toLowerCase()
                .compareTo(_getSongTitle(b).toLowerCase());
          }(),
      };
    });

    _songs
      ..clear()
      ..addAll(filtered);
    _recomputeFilteredSongs();
    _recomputeFavoriteSongs();
  }

  void _recomputeFilteredSongs() {
    final now = DateTime.now();
    final query = _librarySearchQuery.trim().toLowerCase();
    _cachedFilteredSongs = _songs.where((song) {
      if (!LibraryFilterSettings.matchesRecentFilter(
        song,
        _recentFilter,
        now,
      )) {
        return false;
      }
      if (query.isEmpty) return true;
      final title = _getSongTitle(song).toLowerCase();
      final artist = _getSongArtist(song).toLowerCase();
      return title.contains(query) || artist.contains(query);
    }).toList();
  }

  void _recomputeFavoriteSongs() {
    final favorites = _songs.where((s) => _favoriteIds.contains(s.id));
    final query = _favoritesSearchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      _cachedFavoriteSongs = favorites.toList();
      return;
    }
    _cachedFavoriteSongs = favorites.where((song) {
      final title = _getSongTitle(song).toLowerCase();
      final artist = _getSongArtist(song).toLowerCase();
      return title.contains(query) || artist.contains(query);
    }).toList();
  }

  void _recomputeFilteredPlaylists() {
    final query = _playlistSearchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      _cachedFilteredPlaylists = List<PlaylistModelCustom>.from(_playlists);
      return;
    }
    _cachedFilteredPlaylists = _playlists
        .where((p) => p.name.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _refreshLibrary() async {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Buscando nuevas canciones...',
          style: textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        backgroundColor: colors.surfaceElevated,
      ),
    );
    await _loadSongs();
  }

  SongModel? _findDownloadedSong(DownloadedTrackRecord record) {
    final lowerPath = record.savedPath.trim().toLowerCase();
    final lowerFile = record.fileName.trim().toLowerCase();
    final lowerTitle = record.title.trim().toLowerCase();
    final lowerUri = record.mediaStoreUri.trim().toLowerCase();

    for (final song in _songs) {
      if (lowerPath.isNotEmpty && song.data.toLowerCase() == lowerPath) {
        return song;
      }
      if (lowerUri.isNotEmpty && (song.uri ?? '').toLowerCase() == lowerUri) {
        return song;
      }
      if (lowerFile.isNotEmpty &&
          song.data.toLowerCase().endsWith('/$lowerFile')) {
        return song;
      }
    }
    for (final song in _songs) {
      if (lowerTitle.isNotEmpty &&
          song.title.trim().toLowerCase() == lowerTitle) {
        return song;
      }
    }
    return null;
  }

  Future<void> _handleDownloadedTrackAdded(DownloadedTrackRecord record) async {
    await _loadSongs();
    if (_findDownloadedSong(record) == null && mounted) {
      await Future<void>.delayed(LuminaMotion.standardSet.crossfade);
      if (mounted) {
        await _loadSongs();
      }
    }
  }

  Future<bool> _handlePlayDownloadedTrack(DownloadedTrackRecord record) async {
    var song = _findDownloadedSong(record);
    if (song == null) {
      await _loadSongs();
      song = _findDownloadedSong(record);
    }
    if (song == null || !mounted) return false;
    await _playSong(song);
    return true;
  }

  void _openYoutubeDownloadScreen() {
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      Navigator.of(context)
          .push<void>(
            MaterialPageRoute<void>(
              builder: (_) => YoutubeDownloadScreen(
                onDownloadCompleted: _handleDownloadedTrackAdded,
                onPlayDownloadedTrack: _handlePlayDownloadedTrack,
              ),
            ),
          )
          .catchError((Object e, StackTrace s) {
            debugPrint('Error abriendo pantalla de descargas: $e\n$s');
          }),
    );
  }

  List<SongModel> get _filteredSongs => _cachedFilteredSongs;

  List<SongModel> get _favoriteSongs => _cachedFavoriteSongs;

  List<PlaylistModelCustom> get _filteredPlaylists => _cachedFilteredPlaylists;

  void _toggleFavorite(int songId) {
    setState(() {
      if (_favoriteIds.contains(songId)) {
        _favoriteIds.remove(songId);
      } else {
        _favoriteIds.add(songId);
      }
      _recomputeFavoriteSongs();
    });
    _saveFavorites();
  }

  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favorites = prefs.getStringList('favorites') ?? [];
      setState(() {
        _favoriteIds.clear();
        _favoriteIds.addAll(favorites.map((e) => int.parse(e)));
        _recomputeFavoriteSongs();
      });
    } catch (e) {
      debugPrint("Error cargando favoritos: $e");
    }
  }

  Future<void> _saveFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'favorites',
        _favoriteIds.map((e) => e.toString()).toList(),
      );
    } catch (e) {
      debugPrint("Error guardando favoritos: $e");
    }
  }

  Future<void> _loadCustomMetadata() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? encodedData = prefs.getString('custom_metadata');
      if (encodedData != null) {
        final Map<String, dynamic> decodedData = jsonDecode(encodedData);
        setState(() {
          _customMetadata.clear();
          decodedData.forEach((key, value) {
            _customMetadata[int.parse(key)] = Map<String, String>.from(value);
          });
          if (_allRawSongs.isNotEmpty) {
            _recomputeLibrarySongs();
          }
        });
      }
    } catch (e) {
      debugPrint("Error cargando custom metadata: $e");
    }
  }

  Future<void> _saveCustomMetadata() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encodedData = jsonEncode(
        _customMetadata.map((key, value) => MapEntry(key.toString(), value)),
      );
      await prefs.setString('custom_metadata', encodedData);
    } catch (e) {
      debugPrint("Error guardando custom metadata: $e");
    }
  }

  String _getSongTitle(SongModel song) {
    return _customMetadata[song.id]?['title'] ?? song.title;
  }

  String _getSongArtist(SongModel song) {
    return _customMetadata[song.id]?['artist'] ?? song.artist ?? "Desconocido";
  }

  Future<void> _savePlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encodedData = jsonEncode(
        _playlists.map((p) => p.toJson()).toList(),
      );
      await prefs.setString('playlists', encodedData);
    } catch (e) {
      debugPrint("Error guardando playlists: $e");
    }
  }

  Future<void> _loadHiddenSongs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hidden = prefs.getStringList('hidden_songs') ?? [];
      _hiddenSongIds.clear();
      _hiddenSongIds.addAll(
        hidden.map((e) => int.tryParse(e)).whereType<int>(),
      );
    } catch (e) {
      debugPrint("Error cargando canciones ocultas: $e");
    }
  }

  Future<void> _saveHiddenSongs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'hidden_songs',
        _hiddenSongIds.map((e) => e.toString()).toList(),
      );
    } catch (e) {
      debugPrint("Error guardando canciones ocultas: $e");
    }
  }

  void _restoreHiddenSongs() async {
    setState(() {
      _hiddenSongIds.clear();
    });
    await _saveHiddenSongs();
    await _loadSongs();
    if (mounted) {
      final colors = LuminaColors.of(context);
      final textTheme = Theme.of(context).textTheme;
      LuminaHaptics.fire(context, HapticEvent.select);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Canciones ocultas restauradas',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: colors.accent,
        ),
      );
    }
  }

  Future<void> _loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? encodedData = prefs.getString('playlists');
      if (encodedData != null) {
        final List<dynamic> decodedData = jsonDecode(encodedData);
        setState(() {
          _playlists.clear();
          _playlists.addAll(
            decodedData.map((json) {
              final playlist = PlaylistModelCustom.fromJson(json);
              if (_hiddenSongIds.isNotEmpty) {
                playlist.songs.removeWhere((s) => _hiddenSongIds.contains(s.id));
              }
              return playlist;
            }),
          );
          _recomputeFilteredPlaylists();
        });
      }
    } catch (e) {
      debugPrint("Error cargando playlists: $e");
    }
  }

  Future<void> _playSong(
    SongModel song, {
    List<SongModel>? fromList,
    bool? shuffleEnabled,
  }) async {
    final listToPlay = fromList ?? _songs;
    if (listToPlay.isEmpty) return;

    final mediaItems = listToPlay
        .map(
          (s) => MediaItem(
            id: '${s.id}',
            album: s.album ?? "Desconocido",
            title: _getSongTitle(s),
            artist: _getSongArtist(s),
            artUri: Uri.parse(
              'content://media/external/audio/media/${s.id}/albumart',
            ),
            duration: Duration(milliseconds: s.duration ?? 0),
            extras: {'url': s.data},
          ),
        )
        .toList();

    final index = listToPlay.indexWhere((s) => s.id == song.id);
    final safeIndex = index != -1 ? index : 0;

    if (audioHandler is MyAudioHandler) {
      await (audioHandler as MyAudioHandler).playFromList(
        mediaItems,
        initialIndex: safeIndex,
        shuffleEnabled: shuffleEnabled,
      );
    } else {
      await audioHandler.addQueueItems(mediaItems);
      await audioHandler.skipToQueueItem(safeIndex);
      await audioHandler.play();
    }
  }

  void _playPlaylist(
    List<SongModel> playlistSongs, {
    bool shuffle = false,
  }) {
    if (playlistSongs.isEmpty) return;
    final startIndex = shuffle ? Random().nextInt(playlistSongs.length) : 0;
    _playSong(
      playlistSongs[startIndex],
      fromList: playlistSongs,
      shuffleEnabled: shuffle,
    );
  }

  double _listBottomClearance(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + 148;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    return PopScope(
      canPop: _selectedIndex != 2 || _selectedPlaylist == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedIndex == 2 && _selectedPlaylist != null) {
          setState(() => _selectedPlaylist = null);
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          children: [
            _buildMainContent(),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildSpotifyBottomChrome(colors),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpotifyBottomChrome(LuminaColors colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            colors.background.withValues(alpha: 0.92),
            colors.background,
          ],
          stops: const [0.0, 0.38, 0.72],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 16),
          StreamBuilder<MediaItem?>(
            stream: audioHandler.mediaItem,
            builder: (context, snapshot) {
              final item = snapshot.data;
              if (item == null) return const SizedBox.shrink();
              final songId = int.tryParse(item.id) ?? 0;
              return LuminaMiniPlayer(
                item: item,
                audioHandler: audioHandler,
                onTap: _showFullPlayer,
                isFavorite: _favoriteIds.contains(songId),
                onToggleFavorite: songId > 0
                    ? () => _toggleFavorite(songId)
                    : null,
              );
            },
          ),
          _buildBottomNavBar(),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    return FadeIndexedStack(
      index: _selectedIndex,
      children: [
        _buildLibraryContent(),
        _buildFavoritesContent(),
        _buildPlaylistsTabContent(),
        _buildSettingsContent(),
      ],
    );
  }

  Widget _buildPlaylistsTabContent() {
    final motion = LuminaMotion.of(context);
    return AnimatedSwitcher(
      duration: LuminaMotion.resolve(context, motion.medium),
      switchInCurve: motion.emphasized,
      switchOutCurve: motion.press,
      transitionBuilder: (child, animation) {
        if (LuminaMotion.isReduced(context)) {
          return FadeTransition(opacity: animation, child: child);
        }
        final slide = Tween<Offset>(
          begin: const Offset(0.08, 0.0),
          end: Offset.zero,
        ).animate(animation);
        return SlideTransition(
          position: slide,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: _selectedPlaylist != null
          ? KeyedSubtree(
              key: ValueKey('playlist_${_selectedPlaylist!.id}'),
              child: _buildPlaylistDetailView(_selectedPlaylist!),
            )
          : KeyedSubtree(
              key: const ValueKey('playlists_list'),
              child: _buildPlaylistsContent(),
            ),
    );
  }

  Widget _buildLibraryContent() {
    final displaySongs = _filteredSongs;
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildSpotifyTabHeader(
              title: 'Tu biblioteca',
              subtitle: '${displaySongs.length} canciones',
              actions: [
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: _openYoutubeDownloadScreen,
                  icon: Icon(
                    Icons.download_rounded,
                    color: colors.textPrimary,
                  ),
                  tooltip: 'Descargar música MP3',
                ),
                if (displaySongs.isNotEmpty)
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      LuminaHaptics.fire(context, HapticEvent.commit);
                      _playPlaylist(displaySongs, shuffle: true);
                    },
                    icon: Icon(
                      Icons.shuffle_rounded,
                      color: colors.textPrimary,
                    ),
                    tooltip: 'Reproducir en aleatorio',
                  ),
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () {
                    LuminaHaptics.fire(context, HapticEvent.select);
                    _refreshLibrary();
                  },
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: colors.textSecondary,
                  ),
                  tooltip: 'Actualizar biblioteca',
                ),
              ],
            ),
            _buildSearchBar(
              controller: _librarySearchController,
              query: _librarySearchQuery,
              hintText: 'Buscar canciones o artistas',
              onChanged: (value) {
                if (value.isEmpty) {
                  _searchDebounce?.cancel();
                  setState(() {
                    _librarySearchQuery = '';
                    _recomputeFilteredSongs();
                  });
                } else {
                  _scheduleSearchUpdate(() {
                    _librarySearchQuery = value;
                    _recomputeFilteredSongs();
                  });
                }
              },
              onClear: () {
                _searchDebounce?.cancel();
                _librarySearchController.clear();
                setState(() {
                  _librarySearchQuery = '';
                  _recomputeFilteredSongs();
                });
              },
            ),
            LibraryFilterBar(
              activeRecentFilter: _recentFilter,
              activeSortOption: LibraryFilterSettings.instance.sortOption.value,
              onRecentFilterChanged: (filter) {
                setState(() {
                  _recentFilter = filter;
                  _recomputeFilteredSongs();
                });
              },
              onOpenSortSheet: () {
                SortBottomSheet.show(
                  context,
                  onChanged: () {
                    if (mounted) {
                      setState(_recomputeLibrarySongs);
                    }
                  },
                );
              },
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshLibrary,
                color: colors.accent,
                backgroundColor: colors.surfaceElevated,
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: colors.accent,
                        ),
                      )
                    : displaySongs.isEmpty
                    ? ListView(
                        key: const PageStorageKey('library_empty'),
                        padding: EdgeInsetsDirectional.only(
                          bottom: _listBottomClearance(context),
                        ),
                        children: [
                          SizedBox(
                            height: MediaQuery.sizeOf(context).height * 0.14,
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    _permissionDenied
                                        ? Icons.lock_open_rounded
                                        : _recentFilter != RecentAddedFilter.all
                                        ? Icons.schedule_rounded
                                        : Icons.search_off_rounded,
                                    size: 52,
                                    color: _permissionDenied
                                        ? colors.accent
                                        : colors.textTertiary,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _permissionDenied
                                        ? 'Lumina necesita permiso de acceso a tu audio para mostrar tus canciones'
                                        : _librarySearchQuery.trim().isNotEmpty
                                        ? 'Sin resultados para "${_librarySearchQuery.trim()}"'
                                        : _recentFilter != RecentAddedFilter.all
                                        ? 'No hay canciones añadidas en ${_recentFilter.label.toLowerCase()}'
                                        : 'No se encontró música en tu dispositivo',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodyLarge?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                  if (_permissionDenied) ...[
                                    const SizedBox(height: 18),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        LuminaHaptics.fire(
                                          context,
                                          HapticEvent.select,
                                        );
                                        if (_permissionPermanentlyDenied) {
                                          unawaited(
                                            openAppSettings().catchError((
                                              Object e,
                                              StackTrace s,
                                            ) {
                                              debugPrint(
                                                'Error abriendo ajustes: $e\n$s',
                                              );
                                              return false;
                                            }),
                                          );
                                        } else {
                                          setState(() => _isLoading = true);
                                          unawaited(
                                            _requestPermissions().catchError((
                                              Object e,
                                              StackTrace s,
                                            ) {
                                              debugPrint(
                                                'Error solicitando permisos: $e\n$s',
                                              );
                                            }),
                                          );
                                        }
                                      },
                                      icon: Icon(
                                        _permissionPermanentlyDenied
                                            ? Icons.settings_outlined
                                            : Icons.verified_user_outlined,
                                        size: 18,
                                      ),
                                      label: Text(
                                        _permissionPermanentlyDenied
                                            ? 'Abrir ajustes de Android'
                                            : 'Conceder permiso',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: colors.accent,
                                        foregroundColor: colors.onAccent,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            shapes.pill,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_permissionPermanentlyDenied) ...[
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: () {
                                          setState(() => _isLoading = true);
                                          unawaited(
                                            _requestPermissions().catchError((
                                              Object e,
                                              StackTrace s,
                                            ) {
                                              debugPrint(
                                                'Error reintentando permisos: $e\n$s',
                                              );
                                            }),
                                          );
                                        },
                                        child: Text(
                                          'Ya concedí el permiso — Reintentar',
                                          style: textTheme.labelLarge?.copyWith(
                                            color: colors.accentInk,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ] else if (_recentFilter !=
                                          RecentAddedFilter.all &&
                                      _librarySearchQuery.trim().isEmpty) ...[
                                    const SizedBox(height: 14),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        LuminaHaptics.fire(
                                          context,
                                          HapticEvent.select,
                                        );
                                        setState(() {
                                          _recentFilter = RecentAddedFilter.all;
                                          _recomputeFilteredSongs();
                                        });
                                      },
                                      icon: Icon(
                                        Icons.library_music_rounded,
                                        size: 18,
                                        color: colors.textPrimary,
                                      ),
                                      label: Text(
                                        'Ver todas las canciones',
                                        style: textTheme.labelLarge?.copyWith(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                          color: colors.borderMuted,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            shapes.pill,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : StreamBuilder<MediaItem?>(
                        stream: audioHandler.mediaItem,
                        builder: (context, mediaSnapshot) {
                          final playingId = mediaSnapshot.data?.id;
                          return ListView.builder(
                            key: const PageStorageKey('library_list'),
                            itemExtent: 64.0,
                            cacheExtent: 250,
                            padding: EdgeInsetsDirectional.only(
                              top: 4,
                              bottom: _listBottomClearance(context),
                            ),
                            itemCount: displaySongs.length,
                            itemBuilder: (context, index) {
                              final song = displaySongs[index];
                              return _buildMusicCard(
                                song,
                                isSelected: playingId == '${song.id}',
                                fromList: displaySongs,
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavoritesContent() {
    final favorites = _favoriteSongs;
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ColoredBox(
      color: colors.background,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.favoritesGradientTop,
              colors.background,
            ],
            stops: const [0.0, 0.34],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tus me gusta',
                      style: textTheme.headlineMedium?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${favorites.length} canciones',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        if (favorites.isNotEmpty) ...[
                          IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: Icon(
                              Icons.shuffle_rounded,
                              color: colors.textSecondary,
                              size: 26,
                            ),
                            tooltip: 'Reproducir en aleatorio',
                            onPressed: () {
                              LuminaHaptics.fire(context, HapticEvent.commit);
                              _playPlaylist(favorites, shuffle: true);
                            },
                          ),
                          const SizedBox(width: 4),
                          _buildSpotifyPlayFab(
                            size: 52,
                            onTap: () {
                              LuminaHaptics.fire(context, HapticEvent.commit);
                              _playPlaylist(favorites, shuffle: false);
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              _buildSearchBar(
                controller: _favoritesSearchController,
                query: _favoritesSearchQuery,
                hintText: 'Buscar en tus me gusta',
                onChanged: (value) {
                  if (value.isEmpty) {
                    _searchDebounce?.cancel();
                    setState(() {
                      _favoritesSearchQuery = '';
                      _recomputeFavoriteSongs();
                    });
                  } else {
                    _scheduleSearchUpdate(() {
                      _favoritesSearchQuery = value;
                      _recomputeFavoriteSongs();
                    });
                  }
                },
                onClear: () {
                  _searchDebounce?.cancel();
                  _favoritesSearchController.clear();
                  setState(() {
                    _favoritesSearchQuery = '';
                    _recomputeFavoriteSongs();
                  });
                },
              ),
              Expanded(
                child: favorites.isEmpty
                    ? Center(
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: 32,
                            end: 32,
                            bottom: _listBottomClearance(context) * 0.5,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: colors.surfaceHighest,
                                  borderRadius: BorderRadius.circular(
                                    shapes.artworkLarge,
                                  ),
                                ),
                                child: Icon(
                                  Icons.favorite_rounded,
                                  size: 30,
                                  color: colors.accent,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _favoritesSearchQuery.trim().isEmpty
                                    ? 'Aún no tienes canciones favoritas'
                                    : 'Sin resultados en Tus me gusta',
                                textAlign: TextAlign.center,
                                style: textTheme.titleMedium?.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _favoritesSearchQuery.trim().isEmpty
                                    ? 'Pulsa el corazón en cualquier canción para guardarla aquí.'
                                    : 'Prueba con otro título o artista.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : StreamBuilder<MediaItem?>(
                        stream: audioHandler.mediaItem,
                        builder: (context, mediaSnapshot) {
                          final playingId = mediaSnapshot.data?.id;
                          return ListView.builder(
                            key: const PageStorageKey('favorites_list'),
                            itemExtent: 64.0,
                            cacheExtent: 250,
                            padding: EdgeInsetsDirectional.only(
                              top: 4,
                              bottom: _listBottomClearance(context),
                            ),
                            itemCount: favorites.length,
                            itemBuilder: (context, index) {
                              final song = favorites[index];
                              return _buildMusicCard(
                                song,
                                isSelected: playingId == '${song.id}',
                                fromList: favorites,
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpotifyPlayFab({
    required double size,
    required VoidCallback onTap,
  }) {
    final colors = LuminaColors.of(context);
    return Semantics(
      button: true,
      label: 'Reproducir',
      child: Material(
        color: colors.accent,
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              Icons.play_arrow_rounded,
              color: colors.onAccent,
              size: size * 0.56,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaylistsContent() {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final filteredPlaylists = _filteredPlaylists;

    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildSpotifyTabHeader(
              title: 'Tus listas',
              subtitle: '${_playlists.length} playlists',
              actions: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: FilledButton.icon(
                    onPressed: () {
                      LuminaHaptics.fire(context, HapticEvent.select);
                      _openCreatePlaylist();
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      'Nueva',
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.onAccent,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: colors.onAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(shapes.pill),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            _buildPlaylistSearchBar(),
            Expanded(
              child: _playlists.isEmpty
                  ? Center(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: 32,
                          end: 32,
                          bottom: _listBottomClearance(context) * 0.5,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: colors.surfaceHighest,
                                borderRadius: BorderRadius.circular(
                                  shapes.artworkLarge,
                                ),
                              ),
                              child: Icon(
                                Icons.queue_music_rounded,
                                size: 32,
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Crea tu primera playlist',
                              style: textTheme.titleMedium?.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Organiza tus canciones favoritas por estado de ánimo o género.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: () {
                                LuminaHaptics.fire(context, HapticEvent.select);
                                _openCreatePlaylist();
                              },
                              icon: const Icon(Icons.add_rounded, size: 20),
                              label: const Text('Nueva playlist'),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.accent,
                                foregroundColor: colors.onAccent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    shapes.pill,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : filteredPlaylists.isEmpty
                  ? Center(
                      child: Text(
                        'Sin resultados para "${_playlistSearchQuery.trim()}"',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      key: const PageStorageKey('playlists_list'),
                      itemExtent: 78.0,
                      cacheExtent: 250,
                      padding: EdgeInsetsDirectional.only(
                        top: 4,
                        bottom: _listBottomClearance(context),
                      ),
                      itemCount: filteredPlaylists.length,
                      itemBuilder: (context, index) =>
                          _buildPlaylistListRow(filteredPlaylists[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaylistSearchBar() {
    return _buildSearchBar(
      controller: _playlistSearchController,
      query: _playlistSearchQuery,
      hintText: 'Buscar en tus listas',
      onChanged: (value) {
        if (value.isEmpty) {
          _searchDebounce?.cancel();
          setState(() {
            _playlistSearchQuery = '';
            _recomputeFilteredPlaylists();
          });
        } else {
          _scheduleSearchUpdate(() {
            _playlistSearchQuery = value;
            _recomputeFilteredPlaylists();
          });
        }
      },
      onClear: () {
        _searchDebounce?.cancel();
        _playlistSearchController.clear();
        setState(() {
          _playlistSearchQuery = '';
          _recomputeFilteredPlaylists();
        });
      },
    );
  }

  void _showPlaylistQuickMenu(PlaylistModelCustom playlist) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderMuted,
                  borderRadius: BorderRadius.circular(shapes.pill),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: Icon(
                  Icons.image_outlined,
                  color: colors.textSecondary,
                ),
                title: Text(
                  'Cambiar portada',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _changePlaylistCover(playlist);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.edit_outlined,
                  color: colors.textSecondary,
                ),
                title: Text(
                  'Editar lista',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _openEditPlaylist(playlist);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.drive_file_rename_outline_rounded,
                  color: colors.textSecondary,
                ),
                title: Text(
                  'Renombrar lista',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _renamePlaylist(playlist);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: colors.error,
                ),
                title: Text(
                  'Eliminar lista',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _deletePlaylist(playlist);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fila de playlist estilo Spotify Library (`64x64`, `shapes.artworkSmall`).
  Widget _buildPlaylistListRow(PlaylistModelCustom playlist) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          LuminaHaptics.fire(context, HapticEvent.select);
          setState(() => _selectedPlaylist = playlist);
        },
        onLongPress: () => _showPlaylistQuickMenu(playlist),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 7, 4, 7),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: _buildLargePlaylistCover(
                  playlist,
                  radius: shapes.artworkSmall,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Playlist • ${playlist.songs.length} canciones',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
                tooltip: 'Opciones de playlist',
                onPressed: () => _showPlaylistQuickMenu(playlist),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLargePlaylistCover(
    PlaylistModelCustom playlist, {
    double? radius,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final resolvedRadius = radius ?? shapes.artworkLarge;
    final borderRadius = BorderRadius.circular(resolvedRadius);

    Widget buildFallbackCover() {
      if (playlist.songs.isEmpty) {
        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceHighest,
            borderRadius: borderRadius,
          ),
          child: Icon(
            Icons.music_note_rounded,
            size: 32,
            color: colors.textSecondary,
          ),
        );
      }

      if (playlist.songs.length < 4 ||
          playlist.name.toLowerCase().contains('favoritos')) {
        return CachedArtwork(
          songId: playlist.songs[0].id,
          borderRadius: resolvedRadius,
          size: 300,
        );
      }

      return ClipRRect(
        borderRadius: borderRadius,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
          ),
          itemCount: 4,
          itemBuilder: (context, i) => CachedArtwork(
            songId: playlist.songs[i].id,
            borderRadius: 0,
            size: 160,
          ),
        ),
      );
    }

    if (playlist.coverPath != null && playlist.coverPath!.isNotEmpty) {
      return ClipRRect(
        borderRadius: borderRadius,
        child: Image.file(
          File(playlist.coverPath!),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: 420,
          cacheHeight: 420,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => buildFallbackCover(),
        ),
      );
    }

    return buildFallbackCover();
  }

  String _getPlaylistDuration(List<SongModel> songs) {
    int totalMs = songs.fold(0, (sum, song) => sum + (song.duration ?? 0));
    Duration duration = Duration(milliseconds: totalMs);
    int minutes = duration.inMinutes;
    int seconds = duration.inSeconds % 60;
    return '$minutes min $seconds s';
  }

  Widget _buildPlaylistDetailView(PlaylistModelCustom playlist) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final durationText = _getPlaylistDuration(playlist.songs);

    return ColoredBox(
      color: colors.background,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.backdropTop,
              colors.background,
            ],
            stops: const [0.0, 0.48],
          ),
        ),
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              pinned: true,
              leading: IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: colors.textPrimary,
                ),
                tooltip: 'Volver a listas',
                onPressed: () => setState(() => _selectedPlaylist = null),
              ),
              actions: [
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: colors.textPrimary,
                  ),
                  tooltip: 'Más opciones',
                  onPressed: () => _showPlaylistQuickMenu(playlist),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            shapes.artworkLarge,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.shadow,
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: _buildLargePlaylistCover(
                          playlist,
                          radius: shapes.artworkLarge,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      playlist.name,
                      style: textTheme.headlineMedium?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${playlist.songs.length} canciones • $durationText',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        IconButton(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.add_circle_outline_rounded,
                            color: colors.textSecondary,
                            size: 26,
                          ),
                          tooltip: 'Añadir canciones',
                          onPressed: () => _openAddSongsToPlaylist(playlist),
                        ),
                        IconButton(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.edit_outlined,
                            color: colors.textSecondary,
                            size: 24,
                          ),
                          tooltip: 'Editar lista',
                          onPressed: () => _showEditPlaylistDialog(playlist),
                        ),
                        const Spacer(),
                        if (playlist.songs.isNotEmpty) ...[
                          IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: Icon(
                              Icons.shuffle_rounded,
                              color: colors.textSecondary,
                              size: 26,
                            ),
                            tooltip: 'Reproducir en aleatorio',
                            onPressed: () {
                              LuminaHaptics.fire(context, HapticEvent.commit);
                              _playPlaylist(playlist.songs, shuffle: true);
                            },
                          ),
                          const SizedBox(width: 6),
                          _buildSpotifyPlayFab(
                            size: 56,
                            onTap: () {
                              LuminaHaptics.fire(context, HapticEvent.commit);
                              _playPlaylist(playlist.songs, shuffle: false);
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            StreamBuilder<MediaItem?>(
              stream: audioHandler.mediaItem,
              builder: (context, mediaSnapshot) {
                final playingId = mediaSnapshot.data?.id;
                if (playlist.songs.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 32),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.music_note_rounded,
                              size: 48,
                              color: colors.textTertiary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Esta playlist aún no tiene canciones',
                              style: textTheme.bodyLarge?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () =>
                                  _openAddSongsToPlaylist(playlist),
                              icon: const Icon(Icons.add_rounded, size: 20),
                              label: const Text('Añadir canciones'),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.accent,
                                foregroundColor: colors.onAccent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    shapes.pill,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }
                return SliverFixedExtentList(
                  itemExtent: 64.0,
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final song = playlist.songs[index];
                    return _buildMusicCard(
                      song,
                      isSelected: playingId == '${song.id}',
                      fromList: playlist.songs,
                      playlist: playlist,
                    );
                  }, childCount: playlist.songs.length),
                );
              },
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: _listBottomClearance(context)),
            ),
          ],
        ),
      ),
    );
  }

  void _disposeControllersAfterDialog(
    List<TextEditingController> controllers,
  ) {
    unawaited(
      Future<void>.delayed(LuminaMotion.standardSet.long, () {
        for (final c in controllers) {
          c.dispose();
        }
      }),
    );
  }

  void _renamePlaylist(PlaylistModelCustom playlist) {
    final controller = TextEditingController(text: playlist.name);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renombrar lista'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nuevo nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCELAR'),
          ),
          TextButton(
            onPressed: () {
              final trimmed = controller.text.trim();
              if (trimmed.isNotEmpty) {
                setState(() {
                  playlist.name = trimmed;
                  _recomputeFilteredPlaylists();
                });
                _savePlaylists();
                Navigator.pop(context);
              }
            },
            child: const Text('GUARDAR'),
          ),
        ],
      ),
    ).whenComplete(() => _disposeControllersAfterDialog([controller]));
  }

  void _changePlaylistCover(PlaylistModelCustom playlist) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          final index = _playlists.indexWhere((p) => p.id == playlist.id);
          if (index != -1) {
            _playlists[index] = PlaylistModelCustom(
              id: playlist.id,
              name: playlist.name,
              songs: playlist.songs,
              coverPath: picked.path,
            );
            if (_selectedPlaylist?.id == playlist.id) {
              _selectedPlaylist = _playlists[index];
            }
            _recomputeFilteredPlaylists();
          }
        });
        _savePlaylists();
      }
    } catch (e) {
      debugPrint('Error al cambiar portada: $e');
    }
  }

  /// Construye una miniatura 2×2 con dimensiones explícitas para funcionar
  /// correctamente dentro de un AlertDialog.
  Widget _buildDialogCollage(PlaylistModelCustom playlist) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    const double cellSize = 49.0;
    const double gap = 3.0;

    Widget cell(int i) {
      if (i < playlist.songs.length) {
        return CachedArtwork(
          songId: playlist.songs[i].id,
          width: cellSize,
          height: cellSize,
          borderRadius: shapes.artworkSmall,
          size: 100,
        );
      }
      return Container(
        width: cellSize,
        height: cellSize,
        decoration: BoxDecoration(
          color: colors.surfaceHighest,
          borderRadius: BorderRadius.circular(shapes.artworkSmall),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [cell(0), const SizedBox(width: gap), cell(1)],
          ),
          const SizedBox(height: gap),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [cell(2), const SizedBox(width: gap), cell(3)],
          ),
        ],
      ),
    );
  }

  void _showEditPlaylistDialog(PlaylistModelCustom playlist) {
    final nameController = TextEditingController(text: playlist.name);
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    String? localCoverPath = playlist.coverPath;
    final ImagePicker picker = ImagePicker();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            backgroundColor: colors.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(shapes.sheet),
            ),
            title: Row(
              children: [
                Icon(Icons.edit_rounded, color: colors.accent, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Editar lista',
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        final XFile? picked = await picker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 85,
                        );
                        if (picked != null) {
                          setDialogState(() => localCoverPath = picked.path);
                        }
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 110,
                            height: 110,
                            decoration: BoxDecoration(
                              color: colors.surfaceHighest,
                              borderRadius: BorderRadius.circular(
                                shapes.artworkLarge,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                shapes.artworkLarge,
                              ),
                              child:
                                  localCoverPath != null &&
                                      localCoverPath!.isNotEmpty
                                  ? Image.file(
                                      File(localCoverPath!),
                                      fit: BoxFit.cover,
                                      width: 110,
                                      height: 110,
                                      cacheWidth: 260,
                                      cacheHeight: 260,
                                      gaplessPlayback: true,
                                      errorBuilder: (_, _, _) =>
                                          playlist.songs.isEmpty
                                          ? Icon(
                                              Icons.music_note_rounded,
                                              size: 44,
                                              color: colors.textSecondary,
                                            )
                                          : _buildDialogCollage(playlist),
                                    )
                                  : playlist.songs.isEmpty
                                  ? Icon(
                                      Icons.music_note_rounded,
                                      size: 44,
                                      color: colors.textSecondary,
                                    )
                                  : _buildDialogCollage(playlist),
                            ),
                          ),
                          Positioned(
                            bottom: -6,
                            right: -6,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: colors.accent,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: colors.shadow,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                color: colors.onAccent,
                                size: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cambiar portada',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.accentInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: nameController,
                  autofocus: false,
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Nombre de la lista',
                    labelStyle: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                    prefixIcon: Icon(
                      Icons.queue_music_rounded,
                      color: colors.accent,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(shapes.field),
                      borderSide: BorderSide(color: colors.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(shapes.field),
                      borderSide: BorderSide(color: colors.accent, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(
                  'Cancelar',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: colors.onAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(shapes.pill),
                  ),
                ),
                onPressed: () {
                  final newName = nameController.text.trim();
                  Navigator.pop(dialogContext);
                  setState(() {
                    final index = _playlists.indexWhere(
                      (p) => p.id == playlist.id,
                    );
                    if (index != -1) {
                      _playlists[index] = PlaylistModelCustom(
                        id: playlist.id,
                        name: newName.isEmpty ? playlist.name : newName,
                        songs: playlist.songs,
                        coverPath: localCoverPath,
                      );
                      if (_selectedPlaylist?.id == playlist.id) {
                        _selectedPlaylist = _playlists[index];
                      }
                      _recomputeFilteredPlaylists();
                    }
                  });
                  _savePlaylists();
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() => _disposeControllersAfterDialog([nameController]));
  }

  void _openAddSongsToPlaylist(PlaylistModelCustom playlist) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddSongsScreen(
          allSongs: _songs,
          currentPlaylistSongs: playlist.songs,
          customMetadata: _customMetadata,
        ),
      ),
    );

    if (result != null && result is List<SongModel>) {
      setState(() {
        playlist.songs.addAll(result);
      });
      _savePlaylists();
    }
  }

  void _openCreatePlaylist() async {
    final defaultName = "Lista ${_playlists.length + 1}";
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreatePlaylistScreen(
          availableSongs: _songs,
          defaultName: defaultName,
          customMetadata: _customMetadata,
        ),
      ),
    );

    if (result != null && result is PlaylistModelCustom) {
      setState(() {
        _playlists.add(result);
        _recomputeFilteredPlaylists();
      });
      _savePlaylists();
    }
  }

  void _openEditPlaylist(PlaylistModelCustom playlist) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreatePlaylistScreen(
          availableSongs: _songs,
          initialPlaylist: playlist,
          customMetadata: _customMetadata,
        ),
      ),
    );

    if (result != null && result is PlaylistModelCustom) {
      setState(() {
        final index = _playlists.indexWhere((p) => p.id == playlist.id);
        if (index != -1) {
          _playlists[index] = result;
          if (_selectedPlaylist?.id == playlist.id) {
            _selectedPlaylist = result;
          }
          _recomputeFilteredPlaylists();
        }
      });
      _savePlaylists();
    }
  }

  void _deletePlaylist(PlaylistModelCustom playlist) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar lista'),
        content: Text('¿Seguro que quieres eliminar "${playlist.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancelar',
              style: textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _playlists.removeWhere((p) => p.id == playlist.id);
                if (_selectedPlaylist?.id == playlist.id) {
                  _selectedPlaylist = null;
                }
                _recomputeFilteredPlaylists();
              });
              _savePlaylists();
              Navigator.pop(dialogContext);
            },
            child: Text(
              'Eliminar',
              style: textTheme.labelLarge?.copyWith(color: colors.error),
            ),
          ),
        ],
      ),
    );
  }

  void _removeSongFromPlaylist(SongModel song, PlaylistModelCustom playlist) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quitar de la playlist'),
        content: Text(
          '¿Deseas quitar "${_getSongTitle(song)}" de "${playlist.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancelar',
              style: textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() {
                playlist.songs.removeWhere((s) => s.id == song.id);
                final pIndex = _playlists.indexWhere(
                  (p) => p.id == playlist.id,
                );
                if (pIndex != -1 && !identical(_playlists[pIndex], playlist)) {
                  _playlists[pIndex].songs.removeWhere((s) => s.id == song.id);
                }
              });
              _savePlaylists();
              if (mounted) {
                LuminaHaptics.fire(context, HapticEvent.select);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '"${_getSongTitle(song)}" eliminada de "${playlist.name}"',
                    ),
                    backgroundColor: colors.surfaceElevated,
                  ),
                );
              }
            },
            child: Text(
              'Quitar',
              style: textTheme.labelLarge?.copyWith(color: colors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsGroupHeader(String title) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 20, 16, 6),
      child: Text(
        title,
        style: textTheme.titleSmall?.copyWith(color: colors.textPrimary),
      ),
    );
  }

  Widget _buildSettingsContent() {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildSpotifyTabHeader(title: 'Ajustes'),
            Expanded(
              child: ListView(
                padding: EdgeInsetsDirectional.only(
                  bottom: _listBottomClearance(context),
                ),
                children: [
                  _buildSettingsGroupHeader('Apariencia'),
                  _buildSettingTile(
                    icon: Icons.dark_mode_outlined,
                    title: 'Modo Oscuro',
                    subtitle: 'Interfaz oscura optimizada para escucha nocturna',
                    trailing: Switch(
                      value: Theme.of(context).brightness == Brightness.dark,
                      onChanged: (value) {
                        LuminaHaptics.fire(context, HapticEvent.select);
                        widget.onThemeChanged(value);
                      },
                    ),
                  ),
                  ValueListenableBuilder<PlayerBackgroundStyle>(
                    valueListenable: AppearanceSettings.instance.backgroundStyle,
                    builder: (context, style, _) {
                      return _buildSettingTile(
                        icon: Icons.palette_outlined,
                        title: 'Fondo del Reproductor',
                        subtitle: '${style.label} — ${style.description}',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textTertiary,
                        ),
                        onTap: () => _showBackgroundStylePicker(context),
                      );
                    },
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: AppearanceSettings.instance.hapticsEnabled,
                    builder: (context, enabled, _) {
                      return _buildSettingTile(
                        icon: Icons.vibration_rounded,
                        title: 'Respuesta Háptica',
                        subtitle: 'Vibración táctil en botones y controles',
                        trailing: Switch(
                          value: enabled,
                          onChanged: (val) async {
                            await AppearanceSettings.instance
                                .setHapticsEnabled(enabled: val);
                            if (val && context.mounted) {
                              LuminaHaptics.fire(context, HapticEvent.select);
                            }
                          },
                        ),
                      );
                    },
                  ),
                  Divider(color: colors.hairline),
                  _buildSettingsGroupHeader('Reproducción y audio'),
                  const CrossfadeSettingsTile(),
                  const EqualizerSettingsTile(),
                  Divider(color: colors.hairline),
                  _buildSettingsGroupHeader('Biblioteca'),
                  ValueListenableBuilder<MinDurationFilter>(
                    valueListenable: LibraryFilterSettings.instance.minDuration,
                    builder: (context, minDur, _) {
                      return _buildSettingTile(
                        icon: Icons.timer_outlined,
                        title: 'Ocultar Audios Cortos',
                        subtitle: '${minDur.label} — ${minDur.description}',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textTertiary,
                        ),
                        onTap: () => MinDurationFilterSheet.show(
                          context,
                          onChanged: () {
                            if (mounted) {
                              setState(_recomputeLibrarySongs);
                            }
                          },
                        ),
                      );
                    },
                  ),
                  ValueListenableBuilder<Set<String>>(
                    valueListenable:
                        LibraryFilterSettings.instance.blacklistedFolders,
                    builder: (context, folders, _) {
                      return _buildSettingTile(
                        icon: Icons.folder_off_outlined,
                        title: 'Lista Negra de Carpetas',
                        subtitle:
                            '${folders.length} regla(s) activa(s) (ej. WhatsApp, Tonos)',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textTertiary,
                        ),
                        onTap: () => BlacklistFoldersSheet.show(
                          context,
                          detectedFolders: _detectedFolders,
                          onChanged: () {
                            if (mounted) {
                              setState(_recomputeLibrarySongs);
                            }
                          },
                        ),
                      );
                    },
                  ),
                  if (_hiddenSongIds.isNotEmpty)
                    _buildSettingTile(
                      icon: Icons.visibility_outlined,
                      title: 'Restaurar canciones ocultas',
                      subtitle:
                          '${_hiddenSongIds.length} canción(es) oculta(s) de la biblioteca',
                      trailing: TextButton(
                        onPressed: _restoreHiddenSongs,
                        child: Text(
                          'Restaurar',
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.accentInk,
                          ),
                        ),
                      ),
                      onTap: _restoreHiddenSongs,
                    ),
                  Divider(color: colors.hairline),
                  _buildSettingsGroupHeader('Acerca de'),
                  _buildSettingTile(
                    icon: Icons.system_update_rounded,
                    title: 'Buscar Actualizaciones',
                    subtitle: 'Versión actual: v$_versionActual',
                    trailing: _comprobandoActualizacion
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colors.accent,
                              ),
                            ),
                          )
                        : Icon(
                            Icons.cloud_download_outlined,
                            color: colors.textTertiary,
                          ),
                    onTap: _comprobandoActualizacion
                        ? null
                        : _verificarActualizacionManual,
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: 'Aplicación Creada por ',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          TextSpan(
                            text: 'Alvaro Jesus',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.accentInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBackgroundStylePicker(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderMuted,
                      borderRadius: BorderRadius.circular(shapes.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Fondo del Reproductor',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ...PlayerBackgroundStyle.values.map((style) {
                  final isSelected =
                      AppearanceSettings.instance.backgroundStyle.value ==
                      style;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(shapes.card),
                    ),
                    title: Text(
                      style.label,
                      style: textTheme.bodyLarge?.copyWith(
                        color: isSelected
                            ? colors.accentInk
                            : colors.textPrimary,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      style.description,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check_rounded, color: colors.accent)
                        : null,
                    onTap: () async {
                      LuminaHaptics.fire(sheetCtx, HapticEvent.select);
                      await AppearanceSettings.instance.setBackgroundStyle(
                        style,
                      );
                      if (sheetCtx.mounted) {
                        Navigator.pop(sheetCtx);
                      }
                      if (mounted) setState(() {});
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Icon(icon, color: colors.textSecondary, size: 22),
      title: Text(
        title,
        style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            )
          : null,
      trailing: trailing,
      onTap: onTap != null
          ? () {
              LuminaHaptics.fire(context, HapticEvent.select);
              onTap();
            }
          : null,
    );
  }

  void _showSongOptions(
    BuildContext context,
    SongModel song, {
    PlaylistModelCustom? playlist,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.borderMuted,
                    borderRadius: BorderRadius.circular(shapes.pill),
                  ),
                ),
                const SizedBox(height: 14),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: CachedArtwork(
                    songId: song.id,
                    width: 48,
                    height: 48,
                    borderRadius: shapes.artworkSmall,
                    size: 150,
                  ),
                  title: Text(
                    _getSongTitle(song),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    _getSongArtist(song),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                Divider(color: colors.hairline),
                ListTile(
                  leading: Icon(
                    Icons.edit_outlined,
                    color: colors.textSecondary,
                  ),
                  title: Text(
                    'Editar canción',
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _showEditSongDialog(song);
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.playlist_add_rounded,
                    color: colors.textSecondary,
                  ),
                  title: Text(
                    'Agregar a lista de reproducción',
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _showAddToPlaylistDialog(song);
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.queue_music_rounded,
                    color: colors.textSecondary,
                  ),
                  title: Text(
                    'Añadir a la cola de reproducción',
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _addToQueue(song);
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.format_list_bulleted_rounded,
                    color: colors.textSecondary,
                  ),
                  title: Text(
                    'Ver fila de reproducción',
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    QueueBottomSheet.show(context, audioHandler);
                  },
                ),
                if (playlist != null)
                  ListTile(
                    leading: Icon(
                      Icons.playlist_remove_rounded,
                      color: colors.error,
                    ),
                    title: Text(
                      'Quitar de la playlist',
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(bottomSheetContext);
                      _removeSongFromPlaylist(song, playlist);
                    },
                  )
                else
                  ListTile(
                    leading: Icon(
                      Icons.visibility_off_outlined,
                      color: colors.error,
                    ),
                    title: Text(
                      'Ocultar canción',
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.error,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(bottomSheetContext);
                      _deleteSong(song);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _updateAudioHandlerMetadata(SongModel song) {
    (audioHandler as MyAudioHandler).updateSongTag(
      '${song.id}',
      _getSongTitle(song),
      _getSongArtist(song),
    );
  }

  void _clearAudioHandlerMetadata(SongModel song) {
    (audioHandler as MyAudioHandler).clearSongTagOverride('${song.id}');
  }

  void _showEditSongDialog(SongModel song) {
    final titleController = TextEditingController(text: _getSongTitle(song));
    final artistController = TextEditingController(text: _getSongArtist(song));
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(shapes.sheet),
        ),
        title: Row(
          children: [
            Icon(Icons.edit_rounded, color: colors.accent, size: 22),
            const SizedBox(width: 8),
            Text(
              'Editar canción',
              style: textTheme.titleMedium?.copyWith(color: colors.textPrimary),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Título',
                labelStyle: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
                prefixIcon: Icon(
                  Icons.music_note_rounded,
                  color: colors.accent,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(shapes.field),
                  borderSide: BorderSide(color: colors.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(shapes.field),
                  borderSide: BorderSide(color: colors.accent, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: artistController,
              style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Artista',
                labelStyle: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
                prefixIcon: Icon(Icons.person_rounded, color: colors.accent),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(shapes.field),
                  borderSide: BorderSide(color: colors.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(shapes.field),
                  borderSide: BorderSide(color: colors.accent, width: 2),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() {
                _customMetadata.remove(song.id);
                _recomputeLibrarySongs();
              });
              _saveCustomMetadata();
              _clearAudioHandlerMetadata(song);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Canción restablecida al original',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: colors.accent,
                ),
              );
            },
            child: Text(
              'Restablecer',
              style: textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancelar',
              style: textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: colors.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(shapes.pill),
              ),
            ),
            onPressed: () {
              final newTitle = titleController.text.trim();
              final newArtist = artistController.text.trim();
              if (newTitle.isEmpty) return;
              Navigator.pop(dialogContext);
              setState(() {
                _customMetadata[song.id] = {
                  'title': newTitle,
                  'artist': newArtist,
                };
                _recomputeLibrarySongs();
              });
              _saveCustomMetadata();
              _updateAudioHandlerMetadata(song);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Canción actualizada',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: colors.accent,
                ),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ).whenComplete(
      () => _disposeControllersAfterDialog([titleController, artistController]),
    );
  }

  void _showAddToPlaylistDialog(SongModel song) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Agregar a playlist'),
          content: SizedBox(
            width: double.maxFinite,
            child: _playlists.isEmpty
                ? const Text('No tienes listas creadas aún.')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: _playlists.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _playlists.length) {
                        return ListTile(
                          leading: Icon(
                            Icons.add_rounded,
                            color: colors.accent,
                          ),
                          title: Text(
                            'Crear nueva playlist',
                            style: textTheme.bodyLarge?.copyWith(
                              color: colors.accentInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(dialogContext);
                            _openCreatePlaylistWithSong(song);
                          },
                        );
                      }
                      final playlist = _playlists[index];
                      final alreadyAdded = playlist.songs.any(
                        (s) => s.id == song.id,
                      );
                      return ListTile(
                        leading: Icon(
                          Icons.queue_music_rounded,
                          color: colors.textSecondary,
                        ),
                        title: Text(
                          playlist.name,
                          style: textTheme.bodyLarge?.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        trailing: alreadyAdded
                            ? Icon(Icons.check_rounded, color: colors.accent)
                            : null,
                        onTap: () {
                          Navigator.pop(dialogContext);
                          if (!alreadyAdded) {
                            setState(() {
                              playlist.songs.add(song);
                              if (_selectedPlaylist?.id == playlist.id &&
                                  !identical(_selectedPlaylist, playlist)) {
                                _selectedPlaylist?.songs.add(song);
                              }
                            });
                            _savePlaylists();
                            if (mounted) {
                              LuminaHaptics.fire(context, HapticEvent.select);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Agregada a "${playlist.name}"',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.onAccent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: colors.accent,
                                ),
                              );
                            }
                          }
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancelar',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openCreatePlaylistWithSong(SongModel song) async {
    final defaultName = 'Lista ${_playlists.length + 1}';
    final result = await Navigator.push(
      context,
      MaterialPageRoute<PlaylistModelCustom>(
        builder: (context) => CreatePlaylistScreen(
          availableSongs: _songs,
          defaultName: defaultName,
          customMetadata: _customMetadata,
        ),
      ),
    );

    if (result != null) {
      if (!result.songs.any((s) => s.id == song.id)) {
        result.songs.add(song);
      }
      setState(() {
        _playlists.add(result);
        _recomputeFilteredPlaylists();
      });
      _savePlaylists();
      if (!mounted) return;
      final colors = LuminaColors.of(context);
      final textTheme = Theme.of(context).textTheme;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Lista creada y canción agregada',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: colors.accent,
        ),
      );
    }
  }

  Future<void> _addToQueue(SongModel song) async {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;
    try {
      final mediaItem = MediaItem(
        id: '${song.id}',
        album: song.album ?? 'Desconocido',
        title: _getSongTitle(song),
        artist: _getSongArtist(song),
        artUri: Uri.parse(
          'content://media/external/audio/media/${song.id}/albumart',
        ),
        duration: Duration(milliseconds: song.duration ?? 0),
        extras: {'url': song.data},
      );
      await audioHandler.addQueueItem(mediaItem);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(shapes.card),
          ),
          backgroundColor: colors.surfaceElevated,
          content: Row(
            children: [
              Icon(Icons.queue_music_rounded, color: colors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${_getSongTitle(song)} añadida a la cola',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          duration: motion.toastShort,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'No se pudo añadir a la cola: $e',
            style: textTheme.bodyMedium?.copyWith(color: colors.onError),
          ),
          backgroundColor: colors.error,
        ),
      );
    }
  }

  void _deleteSong(SongModel song) {
    final colors = LuminaColors.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ocultar canción'),
        content: Text(
          'Debido a restricciones de Android, la canción no se borrará de tu almacenamiento, pero se ocultará de Lumina Player.\n\n¿Deseas ocultar "${_getSongTitle(song)}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancelar',
              style: textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() {
                _hiddenSongIds.add(song.id);
                _songs.removeWhere((s) => s.id == song.id);
                if (_favoriteIds.contains(song.id)) {
                  _favoriteIds.remove(song.id);
                  _saveFavorites();
                }
                for (final p in _playlists) {
                  p.songs.removeWhere((s) => s.id == song.id);
                }
                _recomputeFilteredSongs();
                _recomputeFavoriteSongs();
              });
              _saveHiddenSongs();
              _savePlaylists();
              if (mounted) {
                LuminaHaptics.fire(context, HapticEvent.select);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '"${_getSongTitle(song)}" ocultada de la biblioteca',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: colors.surfaceElevated,
                    duration: motion.toastShort,
                  ),
                );
              }
            },
            child: Text(
              'Ocultar',
              style: textTheme.labelLarge?.copyWith(color: colors.error),
            ),
          ),
        ],
      ),
    );
  }

  /// Fila compacta de canción estilo Spotify Mobile (sin tarjetas ni bordes).
  ///
  /// Mantiene el segundo indicador no cromático (`graphic_eq_rounded` + peso
  /// `w700`) en la pista activa para cumplir `accessibility-as-code`.
  Widget _buildMusicCard(
    SongModel song, {
    bool isSelected = false,
    List<SongModel>? fromList,
    PlaylistModelCustom? playlist,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isFav = _favoriteIds.contains(song.id);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          LuminaHaptics.fire(context, HapticEvent.select);
          _playSong(song, fromList: fromList);
        },
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 4, 6),
          child: Row(
            children: [
              CachedArtwork(
                songId: song.id,
                width: 48,
                height: 48,
                borderRadius: shapes.artworkSmall,
                size: 150,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isSelected) ...[
                          Icon(
                            Icons.graphic_eq_rounded,
                            size: 16,
                            color: colors.accentInk,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            _getSongTitle(song),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyLarge?.copyWith(
                              color: isSelected
                                  ? colors.accentInk
                                  : colors.textPrimary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _getSongArtist(song),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: isFav ? colors.accent : colors.textTertiary,
                  size: 20,
                ),
                tooltip: isFav ? 'Quitar de favoritos' : 'Añadir a favoritos',
                onPressed: () {
                  LuminaHaptics.fire(context, HapticEvent.select);
                  _toggleFavorite(song.id);
                },
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
                tooltip: 'Opciones de canción',
                onPressed: () =>
                    _showSongOptions(context, song, playlist: playlist),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpotifyTabHeader({
    required String title,
    String? subtitle,
    List<Widget> actions = const [],
  }) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.accent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.music_note_rounded,
              color: colors.onAccent,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.headlineMedium?.copyWith(
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }

  void _showFullPlayer() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FullPlayerScreen(
        audioHandler: audioHandler,
        favoriteIds: _favoriteIds,
        onToggleFavorite: _toggleFavorite,
      ),
    );
  }

  Widget _buildSearchBar({
    required TextEditingController controller,
    required String query,
    required String hintText,
    required ValueChanged<String> onChanged,
    required VoidCallback onClear,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
      child: Container(
        height: 44,
        padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
        decoration: BoxDecoration(
          color: colors.surfaceAlt,
          borderRadius: BorderRadius.circular(shapes.field),
        ),
        child: Row(
          children: [
            Icon(
              Icons.search_rounded,
              color: colors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (query.isNotEmpty)
              IconButton(
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
                tooltip: 'Limpiar búsqueda',
                onPressed: onClear,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavBar() {
    final colors = LuminaColors.of(context);
    final labelStyle = Theme.of(context).textTheme.labelSmall;

    const items = [
      (
        icon: Icons.library_music_outlined,
        activeIcon: Icons.library_music_rounded,
        label: 'Librería',
      ),
      (
        icon: Icons.favorite_border_rounded,
        activeIcon: Icons.favorite_rounded,
        label: 'Favoritos',
      ),
      (
        icon: Icons.queue_music_outlined,
        activeIcon: Icons.queue_music_rounded,
        label: 'Listas',
      ),
      (
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
        label: 'Ajustes',
      ),
    ];

    return SafeArea(
      top: false,
      child: SizedBox(
        height: 58,
        child: Row(
          children: List.generate(items.length, (i) {
            final item = items[i];
            final isSelected = _selectedIndex == i;
            final tint = isSelected ? colors.textPrimary : colors.textSecondary;

            return Expanded(
              child: Semantics(
                button: true,
                selected: isSelected,
                label: item.label,
                child: InkResponse(
                  onTap: () {
                    LuminaHaptics.fire(context, HapticEvent.select);
                    setState(() {
                      _selectedIndex = i;
                      if (i != 2) _selectedPlaylist = null;
                    });
                  },
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected ? item.activeIcon : item.icon,
                        color: tint,
                        size: 24,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: labelStyle?.copyWith(
                          color: tint,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
