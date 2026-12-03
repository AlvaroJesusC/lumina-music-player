import 'package:flutter/material.dart';

import '../services/library_filter_settings.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_motion.dart';
import '../theme/lumina_shapes.dart';

/// Barra horizontal estilo Spotify con chips cápsula de "Añadidas recientemente"
/// (`#1ED760` activo / `#282828` inactivo) y control compacto de ordenamiento.
class LibraryFilterBar extends StatelessWidget {
  final RecentAddedFilter activeRecentFilter;
  final SongSortOption activeSortOption;
  final ValueChanged<RecentAddedFilter> onRecentFilterChanged;
  final VoidCallback onOpenSortSheet;

  const LibraryFilterBar({
    super.key,
    required this.activeRecentFilter,
    required this.activeSortOption,
    required this.onRecentFilterChanged,
    required this.onOpenSortSheet,
  });

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: RecentAddedFilter.values.map((filter) {
                  final isSelected = activeRecentFilter == filter;
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: filter.label,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(shapes.pill),
                        onTap: () {
                          LuminaHaptics.fire(context, HapticEvent.select);
                          onRecentFilterChanged(filter);
                        },
                        child: AnimatedContainer(
                          duration: LuminaMotion.resolve(context, motion.short),
                          curve: motion.emphasized,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colors.accent
                                : colors.surfaceHighest,
                            borderRadius: BorderRadius.circular(shapes.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isSelected) ...[
                                Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: colors.onAccent,
                                ),
                                const SizedBox(width: 4),
                              ] else if (filter != RecentAddedFilter.all) ...[
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 14,
                                  color: colors.textSecondary,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Text(
                                filter.label,
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? colors.onAccent
                                      : colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Ordenar por ${activeSortOption.shortLabel}',
            child: InkWell(
              borderRadius: BorderRadius.circular(shapes.pill),
              onTap: () {
                LuminaHaptics.fire(context, HapticEvent.select);
                onOpenSortSheet();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceHighest,
                  borderRadius: BorderRadius.circular(shapes.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.swap_vert_rounded,
                      size: 16,
                      color: colors.textPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      activeSortOption.shortLabel,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hoja modal estilo Spotify para elegir el ordenamiento de la biblioteca.
class SortBottomSheet extends StatelessWidget {
  final VoidCallback onChanged;

  const SortBottomSheet({
    super.key,
    required this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onChanged,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (_) => SortBottomSheet(onChanged: onChanged),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final current = LibraryFilterSettings.instance.sortOption.value;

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
                'Ordenar canciones por',
                style: textTheme.titleMedium?.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            ...SongSortOption.values.map((option) {
              final isSelected = current == option;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(shapes.card),
                ),
                leading: Icon(
                  option.icon,
                  color: isSelected ? colors.accentInk : colors.textSecondary,
                ),
                title: Text(
                  option.label,
                  style: textTheme.bodyLarge?.copyWith(
                    color: isSelected ? colors.accentInk : colors.textPrimary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                subtitle: Text(
                  option.description,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                trailing: isSelected
                    ? Icon(Icons.check_rounded, color: colors.accent)
                    : null,
                onTap: () async {
                  LuminaHaptics.fire(context, HapticEvent.select);
                  final navigator = Navigator.of(context);
                  await LibraryFilterSettings.instance.setSortOption(option);
                  onChanged();
                  navigator.pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Hoja modal estilo Spotify para elegir el filtro de duración mínima de audios.
class MinDurationFilterSheet extends StatelessWidget {
  final VoidCallback onChanged;

  const MinDurationFilterSheet({
    super.key,
    required this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onChanged,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (_) => MinDurationFilterSheet(onChanged: onChanged),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final current = LibraryFilterSettings.instance.minDuration.value;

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ocultar audios cortos',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Evita que notas de voz de WhatsApp, tonos y sonidos cortos aparezcan en tu biblioteca.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ...MinDurationFilter.values.map((filter) {
              final isSelected = current == filter;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(shapes.card),
                ),
                leading: Icon(
                  filter == MinDurationFilter.off
                      ? Icons.timer_off_outlined
                      : Icons.timer_outlined,
                  color: isSelected ? colors.accentInk : colors.textSecondary,
                ),
                title: Text(
                  filter.label,
                  style: textTheme.bodyLarge?.copyWith(
                    color: isSelected ? colors.accentInk : colors.textPrimary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                subtitle: Text(
                  filter.description,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                trailing: isSelected
                    ? Icon(Icons.check_rounded, color: colors.accent)
                    : null,
                onTap: () async {
                  LuminaHaptics.fire(context, HapticEvent.select);
                  final navigator = Navigator.of(context);
                  await LibraryFilterSettings.instance.setMinDuration(filter);
                  onChanged();
                  navigator.pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Hoja modal para gestionar la Lista Negra de Carpetas (ej. `/WhatsApp/Media/`).
class BlacklistFoldersSheet extends StatefulWidget {
  final Map<String, int> detectedFolders;
  final VoidCallback onChanged;

  const BlacklistFoldersSheet({
    super.key,
    required this.detectedFolders,
    required this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, int> detectedFolders,
    required VoidCallback onChanged,
  }) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (_) => BlacklistFoldersSheet(
        detectedFolders: detectedFolders,
        onChanged: onChanged,
      ),
    );
  }

  @override
  State<BlacklistFoldersSheet> createState() => _BlacklistFoldersSheetState();
}

class _BlacklistFoldersSheetState extends State<BlacklistFoldersSheet> {
  final TextEditingController _pathController = TextEditingController();

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  void _addCustomPath() {
    final raw = _pathController.text.trim();
    if (raw.isEmpty) return;
    LuminaHaptics.fire(context, HapticEvent.commit);
    _pathController.clear();
    LibraryFilterSettings.instance.addBlacklistedFolder(raw).then((_) {
      if (!mounted) return;
      setState(() {});
      widget.onChanged();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final settings = LibraryFilterSettings.instance;
    final rules = settings.blacklistedFolders.value.toList()..sort();
    final folderEntries = widget.detectedFolders.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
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
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Lista negra de carpetas',
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    LuminaHaptics.fire(context, HapticEvent.select);
                    await settings.resetBlacklistedFolders();
                    if (!mounted) return;
                    setState(() {});
                    widget.onChanged();
                  },
                  icon: Icon(
                    Icons.restore_rounded,
                    size: 18,
                    color: colors.accentInk,
                  ),
                  label: Text(
                    'Por defecto',
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.accentInk,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              'Los audios dentro de carpetas bloqueadas (ej. /WhatsApp/Media/) se ignoran automáticamente.',
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: colors.surfaceAlt,
                      borderRadius: BorderRadius.circular(shapes.field),
                      border: Border.all(color: colors.hairline, width: 1),
                    ),
                    child: TextField(
                      controller: _pathController,
                      onSubmitted: (_) => _addCustomPath(),
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Ej: /WhatsApp/Media/ o /Grabaciones',
                        hintStyle: textTheme.bodyMedium?.copyWith(
                          color: colors.textTertiary,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                  ),
                  onPressed: _addCustomPath,
                  icon: const Icon(Icons.add_rounded),
                  tooltip: 'Bloquear ruta',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (folderEntries.isNotEmpty) ...[
                    Text(
                      'CARPETAS DETECTADAS EN TU DISPOSITIVO',
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...folderEntries.map((entry) {
                      final folderPath = entry.key;
                      final count = entry.value;
                      final isBlocked = settings.isFolderBlacklisted(
                        folderPath,
                      );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(shapes.card),
                          border: Border.all(
                            color: isBlocked
                                ? colors.error.withValues(alpha: 0.45)
                                : colors.hairline,
                            width: 1,
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            isBlocked
                                ? Icons.folder_off_rounded
                                : Icons.folder_open_rounded,
                            color: isBlocked ? colors.error : colors.accent,
                          ),
                          title: Text(
                            LibraryFilterSettings.folderDisplayName(folderPath),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '$folderPath • $count audio(s)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          trailing: Switch(
                            value: isBlocked,
                            activeTrackColor: colors.error,
                            onChanged: (_) async {
                              LuminaHaptics.fire(context, HapticEvent.select);
                              await settings.toggleFolder(folderPath);
                              if (!mounted) return;
                              setState(() {});
                              widget.onChanged();
                            },
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    'REGLAS DE EXCLUSIÓN ACTIVAS (${rules.length})',
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: colors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (rules.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No hay carpetas bloqueadas actualmente.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: rules.map((rule) {
                        return Chip(
                          backgroundColor: colors.surface,
                          side: BorderSide(color: colors.hairline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(shapes.pill),
                          ),
                          label: Text(
                            rule,
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          deleteIcon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                          onDeleted: () async {
                            LuminaHaptics.fire(context, HapticEvent.select);
                            await settings.removeBlacklistedRule(rule);
                            if (!mounted) return;
                            setState(() {});
                            widget.onChanged();
                          },
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
