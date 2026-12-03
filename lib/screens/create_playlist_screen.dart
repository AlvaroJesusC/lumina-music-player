import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../models/playlist_model.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_shapes.dart';
import '../widgets/cached_artwork.dart';

/// Pantalla para crear o editar una lista de reproducción (estilo Spotify Mobile).
class CreatePlaylistScreen extends StatefulWidget {
  final List<SongModel> availableSongs;
  final PlaylistModelCustom? initialPlaylist;
  final String? defaultName;
  final Map<int, Map<String, String>> customMetadata;

  const CreatePlaylistScreen({
    super.key,
    required this.availableSongs,
    this.initialPlaylist,
    this.defaultName,
    this.customMetadata = const {},
  });

  @override
  State<CreatePlaylistScreen> createState() => _CreatePlaylistScreenState();
}

class _CreatePlaylistScreenState extends State<CreatePlaylistScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final List<SongModel> _selectedSongs = [];
  final Set<int> _selectedIds = {};
  String _searchQuery = '';
  String? _selectedCoverPath;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    if (widget.initialPlaylist != null) {
      _nameController.text = widget.initialPlaylist!.name;
      _selectedSongs.addAll(widget.initialPlaylist!.songs);
      _selectedIds.addAll(widget.initialPlaylist!.songs.map((s) => s.id));
      _selectedCoverPath = widget.initialPlaylist!.coverPath;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _titleOf(SongModel song) =>
      widget.customMetadata[song.id]?['title'] ?? song.title;

  String _artistOf(SongModel song) =>
      widget.customMetadata[song.id]?['artist'] ?? song.artist ?? 'Desconocido';

  Future<void> _pickCoverImage() async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        setState(() => _selectedCoverPath = picked.path);
      }
    } catch (e) {
      debugPrint('Error al seleccionar imagen: $e');
    }
  }

  void _saveAndClose() {
    LuminaHaptics.fire(context, HapticEvent.success);
    final nameToUse = _nameController.text.trim().isEmpty
        ? (widget.defaultName ?? 'Mi Lista')
        : _nameController.text.trim();

    Navigator.pop(
      context,
      PlaylistModelCustom(
        id:
            widget.initialPlaylist?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        name: nameToUse,
        songs: List.from(_selectedSongs),
        coverPath: _selectedCoverPath,
      ),
    );
  }

  void _toggleSong(SongModel song) {
    LuminaHaptics.fire(context, HapticEvent.select);
    setState(() {
      if (_selectedIds.contains(song.id)) {
        _selectedIds.remove(song.id);
        _selectedSongs.removeWhere((s) => s.id == song.id);
      } else {
        _selectedIds.add(song.id);
        _selectedSongs.add(song);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          widget.initialPlaylist == null ? 'Nueva playlist' : 'Editar playlist',
          style: textTheme.titleMedium?.copyWith(color: colors.textPrimary),
        ),
        backgroundColor: colors.background,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: FilledButton(
                onPressed: _saveAndClose,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: colors.onAccent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(shapes.pill),
                  ),
                ),
                child: Text(
                  'Guardar',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.onAccent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 16),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: _pickCoverImage,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              color: colors.surfaceHighest,
                              borderRadius: BorderRadius.circular(
                                shapes.artworkLarge,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colors.shadow,
                                  blurRadius: 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                shapes.artworkLarge,
                              ),
                              child:
                                  _selectedCoverPath != null &&
                                      _selectedCoverPath!.isNotEmpty
                                  ? Image.file(
                                      File(_selectedCoverPath!),
                                      fit: BoxFit.cover,
                                      width: 96,
                                      height: 96,
                                      cacheWidth: 260,
                                      cacheHeight: 260,
                                      gaplessPlayback: true,
                                      errorBuilder: (_, _, _) => Icon(
                                        Icons.image_search_rounded,
                                        size: 36,
                                        color: colors.textSecondary,
                                      ),
                                    )
                                  : _selectedSongs.isEmpty
                                  ? Icon(
                                      Icons.music_note_rounded,
                                      size: 38,
                                      color: colors.textSecondary,
                                    )
                                  : GridView.builder(
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 2,
                                          ),
                                      itemCount: min(_selectedSongs.length, 4),
                                      itemBuilder: (context, i) =>
                                          CachedArtwork(
                                            songId: _selectedSongs[i].id,
                                            borderRadius: 0,
                                            size: 150,
                                          ),
                                    ),
                            ),
                          ),
                          Positioned(
                            bottom: -4,
                            right: -4,
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: colors.accent,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                color: colors.onAccent,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Portada',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.accentInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    autofocus: widget.initialPlaylist == null,
                    style: textTheme.titleLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Nombre de la playlist',
                      hintStyle: textTheme.titleLarge?.copyWith(
                        color: colors.textTertiary,
                        fontWeight: FontWeight.w500,
                      ),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: colors.hairline),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: colors.accent,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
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
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Buscar canciones...',
                        hintStyle: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 8),
            child: Row(
              children: [
                Text(
                  'Seleccionar canciones',
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_selectedSongs.length} seleccionadas',
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.accentInk,
                  ),
                ),
              ],
            ),
          ),
          Divider(color: colors.hairline),
          Expanded(
            child: Builder(
              builder: (context) {
                final q = _searchQuery.trim().toLowerCase();
                final filteredSongs = q.isEmpty
                    ? widget.availableSongs
                    : widget.availableSongs.where((s) {
                        return _titleOf(s).toLowerCase().contains(q) ||
                            _artistOf(s).toLowerCase().contains(q);
                      }).toList();

                if (filteredSongs.isEmpty) {
                  return Center(
                    child: Text(
                      'Sin resultados',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  itemExtent: 64.0,
                  cacheExtent: 250,
                  itemCount: filteredSongs.length,
                  itemBuilder: (context, index) {
                    final song = filteredSongs[index];
                    final isSelected = _selectedIds.contains(song.id);
                    return InkWell(
                      onTap: () => _toggleSong(song),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          6,
                          16,
                          6,
                        ),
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
                                  Text(
                                    _titleOf(song),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyLarge?.copyWith(
                                      color: isSelected
                                          ? colors.accentInk
                                          : colors.textPrimary,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _artistOf(song),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.add_circle_outline_rounded,
                              color: isSelected
                                  ? colors.accent
                                  : colors.textSecondary,
                              size: 24,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
