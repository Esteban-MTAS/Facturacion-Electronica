import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_theme.dart';
import '../../../../shared/formatting/app_date.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/soft_ui.dart';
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            itemCount: items.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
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
      floatingActionButton: GradientFab(
        label: 'Nueva factura',
        icon: Icons.add_rounded,
        onPressed: () => context.push(InvoiceRoutes.newInvoice),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeader(
            title: 'Mis facturas',
            subtitle: state.total == 0
                ? null
                : state.total == 1
                ? '1 factura emitida'
                : '${state.total} facturas emitidas',
            actions: [
              SoftIconButton(
                tooltip: 'Verificar una factura',
                icon: Icons.verified_rounded,
                color: AppSection.verify.color,
                onPressed: () => context.push(InvoiceRoutes.verify),
              ),
              SoftIconButton(
                tooltip: 'Ver en el mapa',
                icon: Icons.map_rounded,
                color: AppSection.map.color,
                onPressed: () => context.push(InvoiceRoutes.map),
              ),
            ],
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

/// Color del cuadro según el tipo de comprobante (31 crédito fiscal,
/// 32 consumo, 34 nota de crédito…).
Color _typeColor(String tipo) => switch (tipo) {
  '31' => AppSection.invoices.color,
  '32' => AppSection.products.color,
  '33' => AppSection.clients.color,
  '34' => AppSection.videos.color,
  _ => AppSection.forum.color,
};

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
    final p = AppPalette.of(context);
    final fecha = AppDate.fromApi(
      record.fechaEmision ?? record.creado?.toIso8601String(),
    );

    return SoftCard(
      margin: EdgeInsets.zero,
      child: InkWell(
        key: ValueKey('invoice-record-${record.id}'),
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              IconTile(
                icon: Icons.receipt_long_rounded,
                color: _typeColor(record.tipoEcf),
                size: 50,
                iconSize: 20,
                label: Text(record.tipoEcf),
              ),
              const SizedBox(width: 14),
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
                        color: p.muted,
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
