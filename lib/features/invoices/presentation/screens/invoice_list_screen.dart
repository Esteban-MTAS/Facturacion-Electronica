import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/formatting/app_date.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/invoice_history_controller.dart';
import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_record.dart';
import '../invoice_routes.dart';
import '../widgets/dgii_status_badge.dart';

/// «Mis facturas» (HIS-001): lista paginada, acceso al mapa y a una factura
/// nueva.
class InvoiceListScreen extends ConsumerWidget {
  const InvoiceListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(invoiceListControllerProvider);
    final controller = ref.read(invoiceListControllerProvider.notifier);
    final theme = Theme.of(context);

    Widget body;
    if (state.loading && state.facturas.isEmpty) {
      body = const LoadingView(mensaje: 'Cargando tus facturas...');
    } else if (state.failure != null && state.facturas.isEmpty) {
      body = ErrorView(
        mensaje: state.failure!.message,
        onReintentar: controller.refresh,
      );
    } else if (state.facturas.isEmpty) {
      body = RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          children: [
            SizedBox(
              height: 360,
              child: EmptyStateView(
                icono: Icons.receipt_long_outlined,
                mensaje: 'Todavía no has emitido facturas. Las que emitas aparecerán aquí con su estado en la DGII.',
                textoAccion: 'Emitir mi primera factura',
                onAccion: () => context.push(InvoiceRoutes.newInvoice),
              ),
            ),
          ],
        ),
      );
    } else {
      final items = state.facturas;
      body = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400) controller.loadMore();
          return false;
        },
        child: RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            itemCount: items.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              if (i == items.length) {
                return _ListFooter(state: state, onRetry: controller.loadMore);
              }
              return InvoiceRecordTile(
                record: items[i],
                onTap: () => context.push(InvoiceRoutes.detail(items[i].id)),
              );
            },
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-facturas',
        onPressed: () => context.push(InvoiceRoutes.newInvoice),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva factura'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mis facturas',
                        style: theme.textTheme.headlineSmall,
                      ),
                      if (state.total > 0)
                        Text(
                          state.total == 1
                              ? '1 factura emitida'
                              : '${state.total} facturas emitidas',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Verificar una factura',
                  icon: const Icon(Icons.verified_outlined),
                  onPressed: () => context.push(InvoiceRoutes.verify),
                ),
                IconButton(
                  tooltip: 'Ver en el mapa',
                  icon: const Icon(Icons.map_outlined),
                  onPressed: () => context.push(InvoiceRoutes.map),
                ),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  final InvoiceListState state;
  final VoidCallback onRetry;

  const _ListFooter({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.failure != null) {
      return Center(
        child: TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: Text('${state.failure!.message} Toca para reintentar.'),
        ),
      );
    }
    if (state.hasMore) {
      return Center(
        child: TextButton(onPressed: onRetry, child: const Text('Cargar más')),
      );
    }
    return const SizedBox(height: 8);
  }
}

/// Fila de una factura emitida.
class InvoiceRecordTile extends StatelessWidget {
  final InvoiceRecord record;
  final VoidCallback onTap;

  const InvoiceRecordTile({
    super.key,
    required this.record,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fecha = AppDate.fromApi(
      record.fechaEmision ?? record.creado?.toIso8601String(),
    );

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey('invoice-record-${record.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  record.tipoEcf,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.clienteLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [record.ncf, if (fecha.isNotEmpty) fecha].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.outline,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DgiiStatusBadge(estado: record.estado),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                DecimalAmount.money(record.total),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
