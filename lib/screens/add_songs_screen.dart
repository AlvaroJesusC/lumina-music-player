import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_shapes.dart';
import '../widgets/cached_artwork.dart';

/// Pantalla para añadir canciones a una lista de reproducción existente
/// (estilo Spotify Mobile).
class AddSongsScreen extends StatefulWidget {
  final List<SongModel> allSongs;
  final List<SongModel> currentPlaylistSongs;
  final Map<int, Map<String, String>> customMetadata;

  const AddSongsScreen({
    super.key,
    required this.allSongs,
    required this.currentPlaylistSongs,
    this.customMetadata = const {},
  });

  @override
  State<AddSongsScreen> createState() => _AddSongsScreenState();
}

class _AddSongsScreenState extends State<AddSongsScreen> {
  final List<SongModel> _selectedToAdd = [];
  final Set<int> _selectedIds = {};
  final TextEditingController _searchController = TextEditingController();
  late List<SongModel> _notAddedSongs;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    final currentIds = widget.currentPlaylistSongs.map((s) => s.id).toSet();
    _notAddedSongs = widget.allSongs
        .where((s) => !currentIds.contains(s.id))
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _titleOf(SongModel song) =>
      widget.customMetadata[song.id]?['title'] ?? song.title;

  String _artistOf(SongModel song) =>
      widget.customMetadata[song.id]?['artist'] ?? song.artist ?? 'Desconocido';

  void _toggleSong(SongModel song) {
    LuminaHaptics.fire(context, HapticEvent.select);
    setState(() {
      if (_selectedIds.contains(song.id)) {
        _selectedIds.remove(song.id);
        _selectedToAdd.removeWhere((s) => s.id == song.id);
      } else {
        _selectedIds.add(song.id);
        _selectedToAdd.add(song);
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
          'Añadir canciones',
          style: textTheme.titleMedium?.copyWith(color: colors.textPrimary),
        ),
        backgroundColor: colors.background,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: FilledButton(
                onPressed: () {
                  LuminaHaptics.fire(context, HapticEvent.success);
                  Navigator.pop(context, _selectedToAdd);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: colors.onAccent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(shapes.pill),
                  ),
                ),
                child: Text(
                  _selectedToAdd.isEmpty
                      ? 'Listo'
                      : 'Añadir (${_selectedToAdd.length})',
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
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 10),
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
          Expanded(
            child: _notAddedSongs.isEmpty
                ? Center(
                    child: Text(
                      'No hay más canciones para añadir',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  )
                : Builder(
                    builder: (context) {
                      final q = _searchQuery.trim().toLowerCase();
                      final filteredSongs = q.isEmpty
                          ? _notAddedSongs
                          : _notAddedSongs.where((s) {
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
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
