import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_theme.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../application/invoice_status_controller.dart';
import '../../domain/decimal_amount.dart';
import '../../domain/entities/issued_invoice.dart';
import '../invoice_routes.dart';

/// Resultado de la emisión y estado DGII (FAC-003).
///
/// Mientras la DGII no dé un estado final, [InvoiceStatusController]
/// consulta `GET /facturas/{id}/estado` cada 3 s. Al salir de la pantalla
/// se dejan de consultar.
class InvoiceIssuedScreen extends ConsumerWidget {
  final IssuedInvoice? invoice;

  const InvoiceIssuedScreen({super.key, required this.invoice});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = invoice;

    return Scaffold(
      appBar: AppBar(title: const Text('Factura emitida')),
      body: SafeArea(
        child: initial == null
            ? EmptyStateView(
                icono: Icons.receipt_long_outlined,
                mensaje:
                    'No hay datos de la factura. Búscala en «Mis facturas».',
                textoAccion: 'Volver',
                onAccion: () => context.pop(),
              )
            : _IssuedBody(initial: initial),
      ),
    );
  }
}

class _IssuedBody extends ConsumerWidget {
  final IssuedInvoice initial;

  const _IssuedBody({required this.initial});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = invoiceStatusControllerProvider(initial);
    final state = ref.watch(provider);
    final invoice = state.invoice;
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusCard(
                state: state,
                onCheck: () => ref.read(provider.notifier).checkNow(),
              ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('NCF', style: theme.textTheme.bodySmall),
                      SelectableText(
                        invoice.ncf,
                        key: const Key('issued-ncf'),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          invoice.tipoEcf,
                          if (invoice.tipoNombre.isNotEmpty) invoice.tipoNombre,
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (invoice.razonSocialReceptor != null ||
                          invoice.rncReceptor != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          [
                            ?invoice.razonSocialReceptor,
                            if (invoice.rncReceptor != null)
                              'RNC ${invoice.rncReceptor}',
                          ].join(' · '),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                      const Divider(height: 24),
                      _AmountRow('Subtotal', invoice.subtotal),
                      _AmountRow('ITBIS', invoice.totalItbis),
                      _AmountRow('Total', invoice.total, emphasis: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('issued-open-detail'),
                onPressed: () => context.push(InvoiceRoutes.detail(invoice.id)),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Ver PDF y compartir'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () =>
                    context.pushReplacement(InvoiceRoutes.newInvoice),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nueva factura'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => context.pop(),
                child: const Text('Volver al inicio'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final InvoiceStatusState state;
  final VoidCallback onCheck;

  const _StatusCard({required this.state, required this.onCheck});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final estado = state.invoice.estado;

    final (icon, color) = switch (estado) {
      DgiiStatus.aceptado => (Icons.check_circle_rounded, AppColors.green),
      DgiiStatus.aceptadoConObservaciones => (
        Icons.check_circle_outline_rounded,
        AppColors.green,
      ),
      DgiiStatus.rechazado => (Icons.cancel_rounded, scheme.error),
      DgiiStatus.enviado => (Icons.schedule_rounded, scheme.primary),
      DgiiStatus.desconocido => (Icons.help_outline_rounded, scheme.outline),
    };

    final mensaje = state.invoice.mensajeDgii;
    final failure = state.failure;

    return Card(
      key: const Key('issued-status'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 32, semanticLabel: estado.label),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    estado.label,
                    key: const Key('issued-status-label'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            if (mensaje != null) ...[
              const SizedBox(height: 8),
              Text(mensaje, style: theme.textTheme.bodyMedium),
            ],
            if (state.sugerencia != null) ...[
              const SizedBox(height: 8),
              Text(state.sugerencia!, style: theme.textTheme.bodySmall),
            ],
            if (state.polling) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                'Consultando el estado en la DGII…',
                style: theme.textTheme.bodySmall,
              ),
            ] else if (failure != null || state.stoppedWithoutAnswer) ...[
              const SizedBox(height: 12),
              Text(
                failure?.message ??
                    'La DGII todavía no da una respuesta final. Consulta de '
                        'nuevo en unos segundos.',
                key: const Key('issued-status-error'),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: onCheck,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Consultar de nuevo'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final int cents;
  final bool emphasis;

  const _AmountRow(this.label, this.cents, {this.emphasis = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = emphasis
        ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            DecimalAmount.money(cents),
            key: emphasis ? const Key('issued-total') : null,
            style: style,
          ),
        ],
      ),
    );
  }
}
