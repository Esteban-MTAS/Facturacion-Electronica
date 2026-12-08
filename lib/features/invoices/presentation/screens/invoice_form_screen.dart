import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../location/presentation/widgets/location_status_card.dart';
import '../../../dashboard/application/dashboard_providers.dart';
import '../../application/invoice_form_controller.dart';
import '../../application/invoice_history_controller.dart';
import '../../application/invoice_issue_controller.dart';
import '../../application/invoice_providers.dart';
import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_line.dart';
import '../../domain/entities/invoice_type.dart';
import '../../domain/services/invoice_validator.dart';
import '../invoice_routes.dart';
import '../widgets/catalog_pickers.dart';
import '../widgets/invoice_line_editor.dart';
import '../widgets/invoice_summary.dart';

/// Nueva factura 31 o 32 (FAC-001): tipo, cliente, productos, pago,
/// totales comprobados con la API y ubicación (FAC-002).
///
/// «Emitir factura» (FAC-003) envía la factura con la ubicación del momento
/// y abre el resultado con el estado DGII. El cliente y los productos se
/// eligen de los catálogos (FAC-001 parte 2) o se escriben a mano.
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

  Future<void> _pickClient() async {
    FocusScope.of(context).unfocus();
    final cliente = await showClientPicker(context);
    if (cliente == null || !mounted) return;

    _rnc.text = cliente.rncCedula;
    _razonSocial.text = cliente.nombre;
    _direccion.text = cliente.direccion ?? '';
    _controller.applyClient(
      rnc: cliente.rncCedula,
      razonSocial: cliente.nombre,
      direccion: cliente.direccion ?? '',
    );
  }

  Future<void> _pickProduct() async {
    FocusScope.of(context).unfocus();
    final product = await showProductPicker(context);
    if (product == null || !mounted) return;

    // Se abre el editor con los datos del producto para indicar la cantidad.
    final result = await showInvoiceLineEditor(
      context,
      catalogs: widget.catalogs,
      initial: InvoiceLine(
        id: 0,
        descripcion: product.nombre.length > InvoiceLimits.descriptionLength
            ? product.nombre.substring(0, InvoiceLimits.descriptionLength)
            : product.nombre,
        kind: product.kind,
        quantity: 100,
        unitPrice: product.precio,
        itbisRate: product.tasaItbis,
        productoId: product.id,
      ),
    );
    if (result == null || !mounted) return;
    _controller.addLine(result);
  }

  Future<void> _issue() async {
    final form = ref.read(invoiceFormControllerProvider);
    if (!form.readyToIssue) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) =>
          _ConfirmIssueDialog(state: form, catalogs: widget.catalogs),
    );
    if (confirmed != true || !mounted) return;

    final invoice = await ref
        .read(invoiceIssueControllerProvider.notifier)
        .issue();
    if (invoice == null || !mounted) return;

    // La lista de facturas y el dashboard incluyen la factura nueva.
    ref.invalidate(invoiceListControllerProvider);
    ref.invalidate(dashboardStatsProvider);

    context.pushReplacement(InvoiceRoutes.issued, extra: invoice);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(invoiceFormControllerProvider);
    final issueState = ref.watch(invoiceIssueControllerProvider);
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

    return AbsorbPointer(
      // Mientras se emite, la factura no se puede modificar.
      absorbing: issueState.isBusy,
      child: Align(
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
                    OutlinedButton.icon(
                      key: const Key('invoice-pick-client'),
                      onPressed: _pickClient,
                      icon: const Icon(Icons.contacts_outlined),
                      label: const Text('Elegir de mis clientes'),
                    ),
                    const SizedBox(height: 12),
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
                    FilledButton.tonalIcon(
                      key: const Key('invoice-pick-product'),
                      onPressed: _pickProduct,
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Agregar de mi catálogo'),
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
                const SizedBox(height: 12),
                _IssueBar(form: state, issue: issueState, onIssue: _issue),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón «Emitir factura» y resultado del último intento.
class _IssueBar extends StatelessWidget {
  final InvoiceFormState form;
  final InvoiceIssueState issue;
  final VoidCallback onIssue;

  const _IssueBar({
    required this.form,
    required this.issue,
    required this.onIssue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failure = issue.failure;

    final progress = switch (issue.phase) {
      IssuePhase.locating => 'Obteniendo la ubicación del teléfono…',
      IssuePhase.sending => 'Enviando la factura a la DGII…',
      _ => null,
    };

    final error = issue.phase != IssuePhase.failure
        ? null
        : issue.locationMissing
        ? 'No se emitió: falta la ubicación. Revisa «Ubicación de la '
              'factura» y vuelve a intentarlo.'
        : failure?.isRateLimited ?? false
        ? failure!.message
        : '${failure?.message ?? 'No se pudo emitir la factura.'} Puedes '
              'volver a pulsar «Emitir factura»: no se creará una factura '
              'duplicada.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          key: const Key('invoice-issue'),
          texto: 'Emitir factura',
          cargando: issue.isBusy,
          onPressed: form.readyToIssue ? onIssue : null,
        ),
        if (progress != null) ...[
          const SizedBox(height: 8),
          Text(
            progress,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 8),
          SoftCard(
            key: const Key('invoice-issue-error'),
            margin: EdgeInsets.zero,
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      error,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Confirmación antes de emitir: la emisión consume un NCF y no se deshace.
class _ConfirmIssueDialog extends StatelessWidget {
  final InvoiceFormState state;
  final InvoiceCatalogs catalogs;

  const _ConfirmIssueDialog({required this.state, required this.catalogs});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft = state.draft;
    final total = state.check.calculation?.totals.total ?? state.totals.total;
    final typeName = catalogs.typeInfo(draft.type)?.name ?? draft.type.code;
    final cliente = draft.razonSocial.trim().isNotEmpty
        ? draft.razonSocial.trim()
        : draft.normalizedRnc.isNotEmpty
        ? draft.normalizedRnc
        : 'Consumidor final';

    Widget row(String label, String value, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          Expanded(
            child: Text(value, style: style ?? theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );

    return AlertDialog(
      title: const Text('¿Emitir la factura?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('Tipo', '${draft.type.code} · $typeName'),
          row('Cliente', cliente),
          row(
            'Total',
            DecimalAmount.money(total),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Se enviará a la DGII (ambiente de pruebas) con la ubicación del '
            'teléfono y usará un NCF. Una factura emitida no se puede borrar.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Revisar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Emitir'),
        ),
      ],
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

    return SoftCard(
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
      if (line.productoId != null) 'Del catálogo',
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

    return SoftCard(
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
                'Los datos están completos y la API confirmó los totales.',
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
