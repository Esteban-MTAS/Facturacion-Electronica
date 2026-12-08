import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../location/presentation/widgets/location_status_card.dart';
import '../../application/invoice_form_controller.dart';
import '../../application/invoice_providers.dart';
import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_line.dart';
import '../../domain/entities/invoice_type.dart';
import '../../domain/services/invoice_validator.dart';
import '../widgets/invoice_line_editor.dart';
import '../widgets/invoice_summary.dart';

/// Nueva factura 31 o 32 (FAC-001): tipo, cliente, productos, pago,
/// totales comprobados con la API y ubicación (FAC-002).
///
/// La emisión llega con FAC-003, y la selección de clientes y productos de
/// los catálogos con CLI-001 y PRO-001.
class InvoiceFormScreen extends ConsumerWidget {
  const InvoiceFormScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogsState = ref.watch(invoiceCatalogsProvider);
    final catalogs = catalogsState.catalogs;

    return Scaffold(
      appBar: AppBar(title: const Text('Nueva factura')),
      body: SafeArea(
        child: catalogs != null
            ? _InvoiceForm(catalogs: catalogs)
            : catalogsState.failure != null && !catalogsState.loading
            ? ErrorView(
                mensaje: catalogsState.failure!.message,
                onReintentar: () =>
                    ref.read(invoiceCatalogsProvider.notifier).load(),
              )
            : const LoadingView(mensaje: 'Cargando el formulario…'),
      ),
    );
  }
}

class _InvoiceForm extends ConsumerStatefulWidget {
  final InvoiceCatalogs catalogs;

  const _InvoiceForm({required this.catalogs});

  @override
  ConsumerState<_InvoiceForm> createState() => _InvoiceFormState();
}

class _InvoiceFormState extends ConsumerState<_InvoiceForm> {
  late final InvoiceFormController _controller = ref.read(
    invoiceFormControllerProvider.notifier,
  );

  late final _rnc = TextEditingController();
  late final _razonSocial = TextEditingController();
  late final _direccion = TextEditingController();
  late final _notas = TextEditingController();

  @override
  void dispose() {
    _rnc.dispose();
    _razonSocial.dispose();
    _direccion.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _editLine([InvoiceLine? line]) async {
    final result = await showInvoiceLineEditor(
      context,
      catalogs: widget.catalogs,
      initial: line,
    );

    if (result == null || !mounted) return;

    if (line == null) {
      _controller.addLine(result);
    } else {
      _controller.updateLine(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(invoiceFormControllerProvider);
    final draft = state.draft;
    final catalogs = widget.catalogs;

    String? fieldError(InvoiceField field, String text) {
      // Los campos vacíos obligatorios se listan al final («Antes de
      // emitir»); aquí solo se señalan los datos mal escritos.
      if (text.trim().isEmpty) return null;

      for (final issue in state.issues) {
        if (issue.field == field) return issue.message;
      }
      return null;
    }

    final typeInfo = catalogs.typeInfo(draft.type);
    final is31 = draft.type == InvoiceType.creditoFiscal;

    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Section(
                title: 'Tipo de comprobante',
                icon: Icons.description_outlined,
                children: [
                  SegmentedButton<InvoiceType>(
                    segments: [
                      for (final info in catalogs.types)
                        ButtonSegment(
                          value: info.type,
                          label: Text(
                            '${info.type.code} · ${info.type.shortName}',
                          ),
                          tooltip: info.name,
                        ),
                    ],
                    selected: {draft.type},
                    onSelectionChanged: (selection) =>
                        _controller.setType(selection.first),
                  ),
                  if (typeInfo != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      typeInfo.name,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
              _Section(
                title: 'Cliente',
                icon: Icons.person_outline,
                children: [
                  TextField(
                    controller: _rnc,
                    decoration: InputDecoration(
                      labelText: 'RNC o cédula',
                      helperText: is31
                          ? 'Obligatorio: 9 dígitos (RNC) u 11 (cédula)'
                          : 'Opcional; obligatorio desde RD\$250,000',
                      errorText: fieldError(InvoiceField.rnc, draft.rnc),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: _controller.setRnc,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _razonSocial,
                    decoration: InputDecoration(
                      labelText: is31 ? 'Razón social' : 'Nombre (opcional)',
                      errorText: fieldError(
                        InvoiceField.razonSocial,
                        draft.razonSocial,
                      ),
                    ),
                    maxLength: InvoiceLimits.businessNameLength,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: _controller.setRazonSocial,
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _direccion,
                    decoration: const InputDecoration(
                      labelText: 'Dirección (opcional)',
                    ),
                    maxLength: InvoiceLimits.addressLength,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: _controller.setDireccion,
                  ),
                ],
              ),
              _Section(
                title: 'Productos y servicios',
                icon: Icons.shopping_cart_outlined,
                children: [
                  if (draft.lines.isEmpty)
                    Text(
                      'Todavía no hay productos.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  for (final (index, line) in draft.lines.indexed)
                    _LineTile(
                      line: line,
                      subtotal: state.totals.lines[index].subtotal,
                      onEdit: () => _editLine(line),
                      onRemove: () => _controller.removeLine(line.id),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _editLine(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Agregar producto o servicio'),
                  ),
                ],
              ),
              _Section(
                title: 'Totales',
                icon: Icons.calculate_outlined,
                children: [
                  InvoiceTotalsView(totals: state.totals),
                  const SizedBox(height: 12),
                  ApiCheckView(
                    check: state.check,
                    differences: state.differences,
                    onRetry: _controller.recalculate,
                  ),
                ],
              ),
              _Section(
                title: 'Pago',
                icon: Icons.payments_outlined,
                children: [
                  _CatalogDropdown(
                    label: 'Tipo de pago',
                    options: catalogs.tiposPago,
                    value: draft.tipoPago,
                    onChanged: _controller.setTipoPago,
                  ),
                  const SizedBox(height: 12),
                  _CatalogDropdown(
                    label: 'Forma de pago',
                    options: catalogs.formasPago,
                    value: draft.formaPago,
                    onChanged: _controller.setFormaPago,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notas,
                    decoration: const InputDecoration(
                      labelText: 'Notas (opcional)',
                      helperText: 'Se imprimen en el PDF',
                    ),
                    maxLength: InvoiceLimits.notesLength,
                    maxLines: 3,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: _controller.setNotas,
                  ),
                ],
              ),
              const LocationStatusCard(requestOnStart: true),
              const SizedBox(height: 12),
              _Readiness(state: state),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  final InvoiceLine line;
  final int subtotal;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const _LineTile({
    required this.line,
    required this.subtotal,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final details = [
      '${DecimalAmount.quantity(line.quantity)} × '
          '${DecimalAmount.money(line.unitPrice)}',
      line.itbisRate == 0 ? 'Exento' : 'ITBIS ${line.itbisRate} %',
      if (line.discount > 0) 'Descuento ${DecimalAmount.money(line.discount)}',
      if (line.kind == ItemKind.servicio) 'Servicio',
    ].join(' · ');

    return ListTile(
      key: ValueKey('invoice-line-${line.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(line.descripcion),
      subtitle: Text(details),
      onTap: onEdit,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DecimalAmount.money(subtotal),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _CatalogDropdown extends StatelessWidget {
  final String label;
  final List<CatalogOption> options;
  final int value;
  final ValueChanged<int> onChanged;

  const _CatalogDropdown({
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final known = options.any((option) => option.code == value);

    return DropdownButtonFormField<int>(
      initialValue: known ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final option in options)
          DropdownMenuItem(value: option.code, child: Text(option.name)),
      ],
      onChanged: (selected) {
        if (selected != null) onChanged(selected);
      },
    );
  }
}

/// Lo que falta antes de emitir.
class _Readiness extends StatelessWidget {
  final InvoiceFormState state;

  const _Readiness({required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calculation = state.check.calculation;
    final apiRejects =
        state.check.status == ApiCheckStatus.ready &&
        calculation != null &&
        !calculation.validaParaEmitir;

    final pending = [
      for (final issue in state.issues) issue.message,
      if (apiRejects && state.issues.isEmpty)
        'La API indica que la factura todavía no es válida para emitir.',
    ];

    return Card(
      key: const Key('invoice-readiness'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Antes de emitir', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (pending.isEmpty && state.readyToIssue)
              Text(
                'Los datos están completos y la API confirmó los totales. La '
                'emisión estará disponible próximamente.',
                key: const Key('invoice-ready'),
                style: theme.textTheme.bodyMedium,
              )
            else if (pending.isEmpty)
              Text(
                state.check.status == ApiCheckStatus.failure
                    ? 'Falta comprobar los totales con la API.'
                    : 'Esperando la comprobación de la API…',
                style: theme.textTheme.bodyMedium,
              )
            else
              for (final message in pending)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $message', style: theme.textTheme.bodyMedium),
                ),
          ],
        ),
      ),
    );
  }
}
