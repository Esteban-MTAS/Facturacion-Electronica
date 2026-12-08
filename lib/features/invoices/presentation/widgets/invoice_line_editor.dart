import 'package:flutter/material.dart';

import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_line.dart';
import '../../domain/entities/invoice_type.dart';
import '../../domain/services/invoice_calculator.dart';
import '../../domain/services/invoice_validator.dart';

/// Abre el editor de un producto o servicio. Devuelve la línea guardada o
/// `null` si el usuario cancela. Con [initial] edita una línea existente.
Future<InvoiceLine?> showInvoiceLineEditor(
  BuildContext context, {
  required InvoiceCatalogs catalogs,
  InvoiceLine? initial,
}) {
  return showModalBottomSheet<InvoiceLine>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        InvoiceLineEditor(catalogs: catalogs, initial: initial),
  );
}

class InvoiceLineEditor extends StatefulWidget {
  final InvoiceCatalogs catalogs;
  final InvoiceLine? initial;

  const InvoiceLineEditor({super.key, required this.catalogs, this.initial});

  @override
  State<InvoiceLineEditor> createState() => _InvoiceLineEditorState();
}

class _InvoiceLineEditorState extends State<InvoiceLineEditor> {
  final _formKey = GlobalKey<FormState>();

  late final _descripcion = TextEditingController(
    text: widget.initial?.descripcion ?? '',
  );
  late final _cantidad = TextEditingController(
    text: widget.initial == null
        ? '1'
        : DecimalAmount.toInput(widget.initial!.quantity),
  );
  late final _precio = TextEditingController(
    text: widget.initial == null
        ? ''
        : DecimalAmount.toInput(widget.initial!.unitPrice),
  );
  late final _descuento = TextEditingController(
    text: (widget.initial?.discount ?? 0) == 0
        ? ''
        : DecimalAmount.toInput(widget.initial!.discount),
  );

  late ItemKind _kind = widget.initial?.kind ?? ItemKind.bien;
  late int _rate = _initialRate();

  int _initialRate() {
    final rates = widget.catalogs.tasasItbis.map((option) => option.code);
    final wanted = widget.initial?.itbisRate ?? 18;

    return rates.contains(wanted) ? wanted : rates.first;
  }

  @override
  void dispose() {
    _descripcion.dispose();
    _cantidad.dispose();
    _precio.dispose();
    _descuento.dispose();
    super.dispose();
  }

  /// La línea con los valores actuales, o `null` si alguno no es válido.
  InvoiceLine? _currentLine() {
    final quantity = DecimalAmount.parse(_cantidad.text);
    final price = DecimalAmount.parse(_precio.text);
    final discount = _descuento.text.trim().isEmpty
        ? 0
        : DecimalAmount.parse(_descuento.text);

    if (quantity == null || price == null || discount == null) return null;

    var line = InvoiceLine(
      id: widget.initial?.id ?? 0,
      descripcion: _descripcion.text.trim(),
      kind: _kind,
      quantity: quantity,
      unitPrice: price,
      itbisRate: _rate,
      discount: discount,
    );

    // Una línea del catálogo conserva su `producto_id` mientras no cambien
    // los datos del producto.
    final initial = widget.initial;
    if (initial?.productoId != null && initial!.sameProductData(line)) {
      line = InvoiceLine(
        id: line.id,
        descripcion: line.descripcion,
        kind: line.kind,
        quantity: line.quantity,
        unitPrice: line.unitPrice,
        itbisRate: line.itbisRate,
        discount: line.discount,
        productoId: initial.productoId,
      );
    }

    return InvoiceValidator.lineError(line) == null ? line : null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final line = _currentLine();
    if (line != null) Navigator.of(context).pop(line);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _currentLine();
    final previewTotals = preview == null
        ? null
        : InvoiceCalculator.line(preview);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: () => setState(() {}),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null
                    ? 'Agregar producto o servicio'
                    : 'Editar producto o servicio',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descripcion,
                decoration: const InputDecoration(labelText: 'Descripción'),
                maxLength: InvoiceLimits.descriptionLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                validator: InvoiceValidator.description,
              ),
              const SizedBox(height: 4),
              SegmentedButton<ItemKind>(
                segments: [
                  for (final option in widget.catalogs.bienServicio)
                    if (ItemKind.fromCode(option.code) case final kind?)
                      ButtonSegment(
                        value: kind,
                        label: Text(
                          kind == ItemKind.bien ? 'Producto' : 'Servicio',
                        ),
                        tooltip: option.name,
                      ),
                ],
                selected: {_kind},
                onSelectionChanged: (selection) =>
                    setState(() => _kind = selection.first),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cantidad,
                      decoration: const InputDecoration(labelText: 'Cantidad'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      validator: InvoiceValidator.quantity,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _precio,
                      decoration: const InputDecoration(
                        labelText: 'Precio unitario',
                        helperText: 'Sin ITBIS, en RD\$',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      validator: InvoiceValidator.unitPrice,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _rate,
                decoration: const InputDecoration(labelText: 'ITBIS'),
                items: [
                  for (final option in widget.catalogs.tasasItbis)
                    DropdownMenuItem(
                      value: option.code,
                      child: Text(option.name),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _rate = value);
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descuento,
                decoration: const InputDecoration(
                  labelText: 'Descuento (opcional)',
                  helperText: 'Monto total de la línea en RD\$, no porcentaje',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                validator: (value) => InvoiceValidator.discount(
                  value,
                  quantity: _cantidad.text,
                  unitPrice: _precio.text,
                ),
              ),
              const SizedBox(height: 16),
              if (previewTotals != null)
                Text(
                  'Subtotal ${DecimalAmount.money(previewTotals.subtotal)} · '
                  'ITBIS ${DecimalAmount.money(previewTotals.itbis)}',
                  key: const Key('line-preview'),
                  style: theme.textTheme.titleSmall,
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _save,
                child: Text(widget.initial == null ? 'Agregar' : 'Guardar'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
