import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../shared/formatting/app_date.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/soft_ui.dart';
import '../../invoices/domain/decimal_amount.dart';
import '../application/rates_providers.dart';
import '../domain/exchange_rates.dart';

/// Monto con separador de miles y dos decimales, sin símbolo.
String formatRateAmount(num value) {
  // `DecimalAmount.money` da «RD$ 1,234.50»: se quita el símbolo.
  return DecimalAmount.money(DecimalAmount.fromNumber(value)).substring(4);
}

/// Valor de una tasa: dos decimales, o cuatro si es menor que 1 (yen, peso
/// colombiano).
String formatRate(num value) =>
    value >= 1 ? formatRateAmount(value) : value.toStringAsFixed(4);

/// Tasas de cambio contra el peso y conversor (EXT-001).
class RatesScreen extends ConsumerStatefulWidget {
  const RatesScreen({super.key});

  @override
  ConsumerState<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends ConsumerState<RatesScreen> {
  final _amount = TextEditingController(text: '100');
  String? _from;
  String? _to;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _pickDefaults(List<String> monedas, String base) {
    _from ??= monedas.contains('USD')
        ? 'USD'
        : monedas.firstWhere((m) => m != base, orElse: () => base);
    _to ??= base;
  }

  void _convert() {
    FocusScope.of(context).unfocus();
    ref
        .read(ratesControllerProvider.notifier)
        .convert(amountText: _amount.text, de: _from!, a: _to!);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ratesControllerProvider);
    final controller = ref.read(ratesControllerProvider.notifier);
    final rates = state.rates;

    Widget body;
    if (rates == null && state.loading) {
      body = const LoadingView(mensaje: 'Cargando tasas...');
    } else if (rates == null) {
      body = ErrorView(
        mensaje: state.failure?.message ?? 'No se pudieron cargar las tasas.',
        onReintentar: controller.refresh,
      );
    } else {
      _pickDefaults(rates.monedas, rates.base);
      body = RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _Converter(
              monedas: rates.monedas,
              amount: _amount,
              from: _from!,
              to: _to!,
              state: state,
              onFrom: (v) => setState(() => _from = v),
              onTo: (v) => setState(() => _to = v),
              onSwap: () => setState(() {
                final from = _from;
                _from = _to;
                _to = from;
              }),
              onConvert: _convert,
            ),
            const SizedBox(height: 18),
            _RatesList(rates: rates),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tasas de cambio')),
      body: SafeArea(child: body),
    );
  }
}

class _Converter extends StatelessWidget {
  final List<String> monedas;
  final TextEditingController amount;
  final String from;
  final String to;
  final RatesState state;
  final ValueChanged<String> onFrom;
  final ValueChanged<String> onTo;
  final VoidCallback onSwap;
  final VoidCallback onConvert;

  const _Converter({
    required this.monedas,
    required this.amount,
    required this.from,
    required this.to,
    required this.state,
    required this.onFrom,
    required this.onTo,
    required this.onSwap,
    required this.onConvert,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final conversion = state.conversion;

    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Convertir', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            key: const Key('rates-amount'),
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onConvert(),
            decoration: const InputDecoration(labelText: 'Monto'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CurrencyField(
                  key: const Key('rates-from'),
                  label: 'De',
                  value: from,
                  monedas: monedas,
                  onChanged: onFrom,
                ),
              ),
              IconButton(
                key: const Key('rates-swap'),
                tooltip: 'Intercambiar monedas',
                onPressed: onSwap,
                icon: const Icon(Icons.swap_horiz_rounded),
              ),
              Expanded(
                child: _CurrencyField(
                  key: const Key('rates-to'),
                  label: 'A',
                  value: to,
                  monedas: monedas,
                  onChanged: onTo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('rates-convert'),
            onPressed: state.converting ? null : onConvert,
            child: state.converting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Convertir'),
          ),
          if (conversion != null) ...[
            const SizedBox(height: 16),
            Text(
              '${formatRateAmount(conversion.resultado)} ${conversion.a}',
              key: const Key('rates-result'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 2),
            Text(
              '${formatRateAmount(conversion.monto)} ${conversion.de} · '
              '1 ${conversion.de} = ${formatRate(conversion.tasa)} ${conversion.a}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
            ),
          ],
          if (state.conversionError != null) ...[
            const SizedBox(height: 12),
            Text(
              state.conversionError!,
              key: const Key('rates-error'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: p.danger),
            ),
          ],
        ],
      ),
    );
  }
}

class _CurrencyField extends StatelessWidget {
  final String label;
  final String value;
  final List<String> monedas;
  final ValueChanged<String> onChanged;

  const _CurrencyField({
    super.key,
    required this.label,
    required this.value,
    required this.monedas,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      // La clave fuerza el valor nuevo al intercambiar las monedas.
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final m in monedas) DropdownMenuItem(value: m, child: Text(m)),
      ],
      onChanged: (selected) {
        if (selected != null) onChanged(selected);
      },
    );
  }
}

class _RatesList extends StatelessWidget {
  final ExchangeRates rates;

  const _RatesList({required this.rates});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final updated = rates.actualizado;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'Pesos dominicanos por unidad',
            style: theme.textTheme.titleSmall?.copyWith(color: p.muted),
          ),
        ),
        const SizedBox(height: 6),
        SoftCard(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, rate) in rates.tasas.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 72),
                ListTile(
                  key: Key('rate-${rate.moneda}'),
                  leading: IconTile.text(
                    text: rate.moneda,
                    color: AppSection.rates.color,
                    size: 40,
                  ),
                  title: Text(rate.nombre),
                  trailing: Text(
                    'RD\$ ${formatRate(rate.dopPorUnidad)}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          [
            if (updated != null) 'Actualizado ${AppDate.withTime(updated)}.',
            'Fuente: ${rates.fuente ?? 'tasas referenciales de la API'}.',
          ].join(' '),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
        ),
      ],
    );
  }
}
