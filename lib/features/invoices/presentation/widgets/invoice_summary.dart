import 'package:flutter/material.dart';

import '../../../../app/app_theme.dart';
import '../../application/invoice_form_controller.dart';
import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_totals.dart';
import '../../domain/services/invoice_reconciliation.dart';

/// Totales calculados en el teléfono.
class InvoiceTotalsView extends StatelessWidget {
  final InvoiceTotals totals;

  const InvoiceTotalsView({super.key, required this.totals});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget row(String label, int cents, {Key? key, bool strong = false}) {
      final style = strong
          ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)
          : theme.textTheme.bodyMedium;

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: style)),
            Text(DecimalAmount.money(cents), key: key, style: style),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (totals.descuentos > 0) row('Descuentos', totals.descuentos),
        if (totals.gravado18 > 0) row('Gravado 18 %', totals.gravado18),
        if (totals.gravado16 > 0) row('Gravado 16 %', totals.gravado16),
        if (totals.exento > 0) row('Exento', totals.exento),
        row('Subtotal', totals.subtotal, key: const Key('invoice-subtotal')),
        if (totals.itbis18 > 0) row('ITBIS 18 %', totals.itbis18),
        if (totals.itbis16 > 0) row('ITBIS 16 %', totals.itbis16),
        row(
          'Total ITBIS',
          totals.totalItbis,
          key: const Key('invoice-total-itbis'),
        ),
        const Divider(height: 16),
        row(
          'Total',
          totals.total,
          key: const Key('invoice-total'),
          strong: true,
        ),
      ],
    );
  }
}

/// Resultado de la comprobación con `POST /facturas/calcular`.
class ApiCheckView extends StatelessWidget {
  final ApiCheck check;
  final List<TotalsDifference> differences;
  final VoidCallback onRetry;

  const ApiCheckView({
    super.key,
    required this.check,
    required this.differences,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget message(IconData icon, Color color, String text, {Key? key}) {
      return Row(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      );
    }

    final children = <Widget>[];

    switch (check.status) {
      case ApiCheckStatus.idle:
        children.add(
          message(
            Icons.calculate_outlined,
            colors.outline,
            'Agrega productos para comprobar los totales con la API.',
          ),
        );

      case ApiCheckStatus.waiting:
      case ApiCheckStatus.loading:
        children.addAll([
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text('Calculando con la API…', style: theme.textTheme.bodyMedium),
        ]);

      case ApiCheckStatus.failure:
        children.addAll([
          message(
            Icons.error_outline,
            colors.error,
            check.failure?.message ?? 'No se pudo calcular con la API.',
            key: const Key('api-check-failure'),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ),
        ]);

      case ApiCheckStatus.ready:
        final calculation = check.calculation!;

        if (differences.isEmpty) {
          children.add(
            message(
              Icons.check_circle_outline,
              AppPalette.of(context).success,
              'La API confirma los totales.',
              key: const Key('api-check-match'),
            ),
          );
        } else {
          children.add(
            message(
              Icons.warning_amber_rounded,
              AppPalette.of(context).warning,
              'La API calculó montos distintos. Al emitir se usan los de la '
              'API.',
              key: const Key('api-check-mismatch'),
            ),
          );

          for (final difference in differences) {
            final local = difference.isCount
                ? '${difference.local}'
                : DecimalAmount.money(difference.local);
            final api = difference.isCount
                ? '${difference.api}'
                : DecimalAmount.money(difference.api);

            children.add(
              Padding(
                padding: const EdgeInsets.only(left: 28, top: 4),
                child: Text(
                  '${difference.label}: teléfono $local · API $api',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            );
          }
        }

        if (calculation.envioDgii.isNotEmpty) {
          children.addAll([
            const SizedBox(height: 8),
            Text(
              'Envío a la DGII: ${calculation.envioDgii}',
              style: theme.textTheme.bodySmall,
            ),
          ]);
        }

        for (final aviso in calculation.avisos) {
          children.addAll([
            const SizedBox(height: 8),
            message(Icons.info_outline, AppPalette.of(context).warning, aviso),
          ]);
        }
    }

    return Column(
      key: const Key('api-check'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}
