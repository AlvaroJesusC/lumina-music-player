import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ota_update/ota_update.dart';

import '../modelos/modelo_info_actualizacion.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_shapes.dart';

/// Diálogo adaptativo estilo Spotify Mobile para presentar nuevas actualizaciones
/// de Lumina Player, descargar el APK en segundo plano y lanzar el instalador nativo.
class DialogoActualizacion extends StatefulWidget {
  final ModeloInfoActualizacion info;

  const DialogoActualizacion({super.key, required this.info});

  /// Muestra el diálogo modal de actualización sobre el contexto actual.
  static Future<void> mostrar(
    BuildContext context, {
    required ModeloInfoActualizacion info,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoActualizacion(info: info),
    );
  }

  @override
  State<DialogoActualizacion> createState() => _DialogoActualizacionState();
}

class _DialogoActualizacionState extends State<DialogoActualizacion> {
  StreamSubscription<OtaEvent>? _subscripcion;
  bool _descargando = false;
  double _progreso = 0.0;
  String _estadoMensaje = '';
  String? _errorMensaje;

  @override
  void dispose() {
    _subscripcion?.cancel();
    super.dispose();
  }

  void _iniciarActualizacion() {
    LuminaHaptics.fire(context, HapticEvent.commit);

    setState(() {
      _descargando = true;
      _errorMensaje = null;
      _progreso = 0.0;
      _estadoMensaje = 'Conectando con el servidor...';
    });

    try {
      _subscripcion = OtaUpdate()
          .execute(
            widget.info.urlDescargaApk,
            destinationFilename: widget.info.nombreArchivo,
          )
          .listen(
            (OtaEvent event) {
              if (!mounted) return;
              switch (event.status) {
                case OtaStatus.DOWNLOADING:
                  final p = double.tryParse(event.value ?? '0') ?? 0.0;
                  setState(() {
                    _progreso = (p / 100.0).clamp(0.0, 1.0);
                    _estadoMensaje = 'Descargando: ${p.toInt()}%';
                  });
                case OtaStatus.INSTALLING:
                  setState(() {
                    _progreso = 1.0;
                    _estadoMensaje = 'Abriendo instalador del sistema...';
                  });
                  LuminaHaptics.fire(context, HapticEvent.success);
                case OtaStatus.INSTALLATION_DONE:
                  setState(() => _estadoMensaje = 'Instalación finalizada.');
                case OtaStatus.INSTALLATION_ERROR:
                  LuminaHaptics.fire(context, HapticEvent.reject);
                  setState(() {
                    _descargando = false;
                    _errorMensaje =
                        'No se pudo iniciar el instalador. Verifica los permisos de instalación de la app.';
                  });
                case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
                  LuminaHaptics.fire(context, HapticEvent.reject);
                  setState(() {
                    _descargando = false;
                    _errorMensaje =
                        'Permiso denegado para instalar fuentes desconocidas. Concede el permiso en Ajustes de Android.';
                  });
                case OtaStatus.DOWNLOAD_ERROR:
                  LuminaHaptics.fire(context, HapticEvent.reject);
                  setState(() {
                    _descargando = false;
                    _errorMensaje =
                        'Error de conexión al descargar la actualización. Revisa tu red.';
                  });
                case OtaStatus.INTERNAL_ERROR:
                  LuminaHaptics.fire(context, HapticEvent.reject);
                  setState(() {
                    _descargando = false;
                    _errorMensaje =
                        'Error interno del actualizador: ${event.value ?? ""}';
                  });
                case OtaStatus.ALREADY_RUNNING_ERROR:
                  setState(() => _estadoMensaje = 'Descarga en curso...');
                case OtaStatus.CHECKSUM_ERROR:
                  LuminaHaptics.fire(context, HapticEvent.reject);
                  setState(() {
                    _descargando = false;
                    _errorMensaje =
                        'Error de verificación en el archivo descargado. Intenta de nuevo.';
                  });
                case OtaStatus.CANCELED:
                  setState(() {
                    _descargando = false;
                    _estadoMensaje = 'Descarga cancelada.';
                  });
              }
            },
            onError: (dynamic error) {
              if (!mounted) return;
              LuminaHaptics.fire(context, HapticEvent.reject);
              setState(() {
                _descargando = false;
                _errorMensaje = 'Error en la actualización: $error';
              });
            },
          );
    } catch (e) {
      if (!mounted) return;
      LuminaHaptics.fire(context, HapticEvent.reject);
      setState(() {
        _descargando = false;
        _errorMensaje = 'Excepción al iniciar descarga: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final tamano = widget.info.tamanoLegible;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(shapes.sheet),
          border: Border.all(color: colors.hairline, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(shapes.artworkMedium),
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    color: colors.accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Actualización disponible',
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(shapes.badge),
                            ),
                            child: Text(
                              'v${widget.info.versionActual} ➜ v${widget.info.versionRemota}',
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.accentInk,
                              ),
                            ),
                          ),
                          if (tamano.isNotEmpty)
                            Text(
                              '($tamano)',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Novedades de esta versión:',
              style: textTheme.titleSmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 150),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(shapes.field),
                border: Border.all(color: colors.hairline),
              ),
              child: Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Text(
                    widget.info.notasCambios,
                    style: textTheme.bodyMedium?.copyWith(
                      height: 1.45,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (_descargando) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(shapes.pill),
                child: LinearProgressIndicator(
                  value: _progreso > 0 ? _progreso : null,
                  minHeight: 5,
                  backgroundColor: colors.trackBase,
                  valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _estadoMensaje,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (_progreso > 0)
                    Text(
                      '${(_progreso * 100).toInt()}%',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.accentInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (_errorMensaje != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(shapes.card),
                  border: Border.all(
                    color: colors.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: colors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMensaje!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.error,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!_descargando)
                  TextButton(
                    onPressed: () {
                      LuminaHaptics.fire(context, HapticEvent.select);
                      Navigator.pop(context);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: colors.textSecondary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(shapes.pill),
                      ),
                    ),
                    child: Text(
                      'Más tarde',
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _descargando ? null : _iniciarActualizacion,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(shapes.pill),
                    ),
                  ),
                  child: Text(
                    _descargando
                        ? 'Descargando...'
                        : (_errorMensaje != null
                              ? 'Reintentar'
                              : 'Actualizar ahora'),
                    style: textTheme.labelLarge?.copyWith(
                      color: colors.onAccent,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
