import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/app_feedback.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../invoices/domain/decimal_amount.dart';
import '../../../invoices/domain/entities/invoice_line.dart';
import '../../../invoices/domain/entities/invoice_type.dart';
import '../../application/product_providers.dart';
import '../../domain/entities/product.dart';
import '../../../../shared/widgets/fields_on_background.dart';

/// Validaciones del formulario de producto (las mismas reglas que la API).
abstract final class ProductValidators {
  static String? name(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escribe el nombre que saldrá en la factura.';
    if (text.length > InvoiceLimits.descriptionLength) {
      return 'Máximo ${InvoiceLimits.descriptionLength} caracteres.';
    }
    return null;
  }

  static String? price(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escribe el precio sin ITBIS.';
    if (DecimalAmount.hasTooManyDecimals(text)) return 'Usa hasta 2 decimales.';
    final cents = DecimalAmount.parse(text);
    if (cents == null) return 'Escribe un número, por ejemplo 850 o 99.50.';
    if (cents <= 0) return 'El precio debe ser mayor que 0.';
    if (cents > InvoiceLimits.maxUnitPrice) {
      return 'El precio es demasiado alto.';
    }
    return null;
  }
}

/// Alta y edición de un producto o servicio (PRO-001).
class ProductFormScreen extends ConsumerStatefulWidget {
  final Product? product;

  const ProductFormScreen({super.key, this.product});

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.nombre);
  late final _price = TextEditingController(
    text: widget.product == null
        ? ''
        : DecimalAmount.toInput(widget.product!.precio),
  );
  late final _code = TextEditingController(text: widget.product?.codigo);
  late final _category = TextEditingController(text: widget.product?.categoria);
  late final _description = TextEditingController(
    text: widget.product?.descripcion,
  );
  late int _itbis = widget.product?.tasaItbis ?? 18;
  late ItemKind _kind = widget.product?.kind ?? ItemKind.bien;
  late bool _active = widget.product?.activo ?? true;
  bool _saving = false;

  bool get _editing => widget.product != null;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _code.dispose();
    _category.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final input = ProductInput(
      nombre: _name.text,
      precio: DecimalAmount.parse(_price.text)!,
      codigo: _code.text,
      categoria: _category.text,
      descripcion: _description.text,
      tasaItbis: _itbis,
      kind: _kind,
      activo: _active,
    );

    setState(() => _saving = true);
    try {
      final controller = ref.read(productsControllerProvider.notifier);
      if (_editing) {
        await controller.edit(widget.product!.id, input);
      } else {
        await controller.create(input);
      }
      if (!mounted) return;
      showAppMessage(
        context,
        _editing ? 'Producto actualizado.' : 'Producto creado.',
      );
      context.pop();
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cents = DecimalAmount.parse(_price.text);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar producto' : 'Nuevo producto'),
      ),
      body: FieldsOnBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<ItemKind>(
                    segments: const [
                      ButtonSegment(
                        value: ItemKind.bien,
                        label: Text('Producto'),
                        icon: Icon(Icons.inventory_2_outlined),
                      ),
                      ButtonSegment(
                        value: ItemKind.servicio,
                        label: Text('Servicio'),
                        icon: Icon(Icons.handyman_outlined),
                      ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() => _kind = s.first),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _name,
                    label: 'Nombre',
                    validator: ProductValidators.name,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _price,
                    validator: ProductValidators.price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Precio sin ITBIS',
                      prefixText: 'RD\$ ',
                      helperText: cents == null || _itbis == 0
                          ? null
                          : 'Con ITBIS: ${DecimalAmount.money(cents + (cents * _itbis / 100).round())}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _itbis,
                    decoration: const InputDecoration(labelText: 'ITBIS'),
                    items: [
                      for (final rate in InvoiceLimits.itbisRates)
                        DropdownMenuItem(
                          value: rate,
                          child: Text(rate == 0 ? 'Exento (0 %)' : '$rate %'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _itbis = v ?? 18),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _code,
                    label: 'Código (opcional)',
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _category,
                    label: 'Categoría (opcional)',
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _description,
                    maxLines: 3,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Descripción (opcional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Disponible para facturar'),
                    subtitle: Text(
                      _active
                          ? 'Aparece al elegir productos en una factura.'
                          : 'No aparece al facturar.',
                      style: theme.textTheme.bodySmall,
                    ),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    texto: _editing ? 'Guardar cambios' : 'Crear producto',
                    cargando: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
