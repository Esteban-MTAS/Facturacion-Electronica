import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/soft_ui.dart';
import '../../application/location_controller.dart';
import '../../domain/entities/geo_location.dart';
import '../../domain/location_failure.dart';

/// Estado de la ubicación con sus acciones (FAC-002).
///
/// Pensada para reutilizarse en el formulario de factura (FAC-001/FAC-003).
/// Si el usuario va a los ajustes para activar el GPS o el permiso, la
/// lectura se repite al volver a la app.
class LocationStatusCard extends ConsumerStatefulWidget {
  /// Pide la ubicación al mostrarse por primera vez.
  final bool requestOnStart;

  const LocationStatusCard({super.key, this.requestOnStart = false});

  @override
  ConsumerState<LocationStatusCard> createState() => _LocationStatusCardState();
}

class _LocationStatusCardState extends ConsumerState<LocationStatusCard> {
  late final AppLifecycleListener _lifecycle;

  LocationController get _controller =>
      ref.read(locationControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => _controller.onAppResumed(),
    );

    if (widget.requestOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.obtain();
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(locationControllerProvider);
    final theme = Theme.of(context);

    return SoftCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ubicación de la factura',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...switch (state.status) {
              LocationStatus.idle => _idle(),
              LocationStatus.loading => _loading(theme),
              LocationStatus.ready => _ready(theme, state.location!),
              LocationStatus.failure => _failure(theme, state.failure!),
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _idle() => [
    const Text('Todavía no se ha obtenido la ubicación.'),
    const SizedBox(height: 12),
    FilledButton.icon(
      onPressed: _controller.refresh,
      icon: const Icon(Icons.my_location_rounded),
      label: const Text('Obtener ubicación'),
    ),
  ];

  List<Widget> _loading(ThemeData theme) => [
    const LinearProgressIndicator(),
    const SizedBox(height: 12),
    Text('Obteniendo la ubicación…', style: theme.textTheme.bodyMedium),
  ];

  List<Widget> _ready(ThemeData theme, GeoLocation location) => [
    Text(
      'Ubicación obtenida',
      key: const Key('location-ready'),
      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 4),
    Text(
      'Latitud ${location.latitud.toStringAsFixed(6)} · '
      'Longitud ${location.longitud.toStringAsFixed(6)}',
    ),
    Text(
      'Precisión: ±${location.precisionMetros.round()} m · '
      'Obtenida a las ${_time(location.obtenidaEn)}',
      style: theme.textTheme.bodySmall,
    ),
    if (location.aproximada) ...[
      const SizedBox(height: 8),
      Text(
        'Solo se permitió la ubicación aproximada. Activa «Ubicación precisa» '
        'en los permisos de la app para mayor exactitud.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.tertiary,
        ),
      ),
    ],
    const SizedBox(height: 8),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _controller.refresh,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Actualizar'),
      ),
    ),
  ];

  List<Widget> _failure(ThemeData theme, LocationFailure failure) {
    final target = failure.settingsTarget;

    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(child: Text(failure.message)),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (target != null)
            FilledButton.icon(
              onPressed: _controller.openSettings,
              icon: const Icon(Icons.settings_outlined),
              label: Text(
                target == LocationSettingsTarget.locationSettings
                    ? 'Activar ubicación'
                    : 'Abrir ajustes',
              ),
            ),
          OutlinedButton.icon(
            onPressed: _controller.refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    ];
  }

  static String _time(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }
}
