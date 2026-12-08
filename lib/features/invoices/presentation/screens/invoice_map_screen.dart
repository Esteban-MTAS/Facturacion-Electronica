import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/invoice_history_controller.dart';
import '../../domain/entities/invoice_record.dart';
import '../invoice_routes.dart';
import '../widgets/dgii_status_badge.dart';
import 'invoice_list_screen.dart';

/// Mapa con un marcador por factura, en el lugar donde se emitió (HIS-003).
///
/// Usa los mapas de OpenStreetMap (sin clave de API).
class InvoiceMapScreen extends ConsumerWidget {
  /// Factura que se resalta al abrir (desde el detalle).
  final String? focusId;

  const InvoiceMapScreen({super.key, this.focusId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(invoiceMapProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mapa de facturas')),
      body: async.when(
        loading: () => const LoadingView(mensaje: 'Ubicando tus facturas...'),
        error: (error, _) => ErrorView(
          mensaje: error is ApiException
              ? error.message
              : 'No se pudieron cargar las facturas.',
          onReintentar: () => ref.invalidate(invoiceMapProvider),
        ),
        data: (facturas) => facturas.isEmpty
            ? const EmptyStateView(
                icono: Icons.location_off_outlined,
                mensaje: 'Aún no hay facturas con ubicación. Cada factura que emitas aparecerá aquí.',
              )
            : _InvoiceMap(facturas: facturas, focusId: focusId),
      ),
    );
  }
}

class _InvoiceMap extends StatefulWidget {
  final List<InvoiceRecord> facturas;
  final String? focusId;

  const _InvoiceMap({required this.facturas, this.focusId});

  @override
  State<_InvoiceMap> createState() => _InvoiceMapState();
}

class _InvoiceMapState extends State<_InvoiceMap> {
  late InvoiceRecord? _selected = widget.facturas
      .where((f) => f.id == widget.focusId)
      .firstOrNull;

  LatLng _point(InvoiceRecord f) => LatLng(f.latitud!, f.longitud!);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected;
    final points = [for (final f in widget.facturas) _point(f)];

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: selected != null ? _point(selected) : points.first,
            initialZoom: 15,
            initialCameraFit: selected != null
                ? null
                : CameraFit.coordinates(
                    coordinates: points,
                    padding: const EdgeInsets.all(64),
                    maxZoom: 16,
                  ),
            onTap: (_, _) => setState(() => _selected = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.facturacion_electronica',
            ),
            MarkerLayer(
              markers: [
                for (final f in widget.facturas)
                  Marker(
                    point: _point(f),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => setState(() => _selected = f),
                      child: Icon(
                        Icons.location_on_rounded,
                        size: 44,
                        color: f.id == selected?.id
                            ? scheme.secondary
                            : dgiiStatusStyle(f.estado, context).$2,
                      ),
                    ),
                  ),
              ],
            ),
            // Por encima de la barra de gestos de Android.
            SafeArea(
              child: SimpleAttributionLayer.singleLink(
                text: '© colaboradores de OpenStreetMap',
              ),
            ),
          ],
        ),
        Positioned(
          left: 12,
          top: 12,
          child: Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(999),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                widget.facturas.length == 1
                    ? '1 factura en el mapa'
                    : '${widget.facturas.length} facturas en el mapa',
              ),
            ),
          ),
        ),
        if (selected != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 24,
            child: SafeArea(
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(18),
                child: InvoiceRecordTile(
                  record: selected,
                  onTap: () => context.push(InvoiceRoutes.detail(selected.id)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
