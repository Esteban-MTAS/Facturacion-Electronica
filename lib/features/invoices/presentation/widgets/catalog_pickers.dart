import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/search_box.dart';
import '../../../clientes/application/cliente_providers.dart';
import '../../../clientes/domain/entities/cliente.dart';
import '../../../products/application/product_providers.dart';
import '../../../products/domain/entities/product.dart';
import '../../../products/presentation/screens/products_list_screen.dart';

/// Elige un cliente del catálogo (CLI-001) para la factura (FAC-001 parte 2).
Future<Cliente?> showClientPicker(BuildContext context) {
  return showModalBottomSheet<Cliente>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CatalogPicker<Cliente>(
      title: 'Elegir cliente',
      hint: 'Buscar por nombre o RNC',
      emptyMessage: 'No hay clientes. Créalos en la pestaña Clientes para elegirlos aquí.',
      load: (ref, query) =>
          ref.read(clienteRepositoryProvider).obtenerClientes(busqueda: query),
      itemBuilder: (context, cliente, onTap) => ListTile(
        key: ValueKey('pick-client-${cliente.id}'),
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(cliente.nombre),
        subtitle: Text(
          cliente.rncCedula.isEmpty ? 'Sin RNC' : 'RNC ${cliente.rncCedula}',
        ),
        onTap: onTap,
      ),
    ),
  );
}

/// Elige un producto activo del catálogo (PRO-001).
Future<Product?> showProductPicker(BuildContext context) {
  return showModalBottomSheet<Product>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CatalogPicker<Product>(
      title: 'Elegir producto o servicio',
      hint: 'Buscar por nombre o código',
      emptyMessage:
          'No hay productos disponibles. Créalos en la pestaña Productos.',
      load: (ref, query) async {
        final list = await ref
            .read(productRepositoryProvider)
            .fetchProducts(query: query);
        return list.where((p) => p.activo).toList();
      },
      itemBuilder: (context, product, onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: ProductTile(
          key: ValueKey('pick-product-${product.id}'),
          product: product,
          onTap: onTap,
        ),
      ),
    ),
  );
}

class _CatalogPicker<T> extends ConsumerStatefulWidget {
  final String title;
  final String hint;
  final String emptyMessage;
  final Future<List<T>> Function(WidgetRef ref, String query) load;
  final Widget Function(BuildContext context, T item, VoidCallback onTap)
  itemBuilder;

  const _CatalogPicker({
    required this.title,
    required this.hint,
    required this.emptyMessage,
    required this.load,
    required this.itemBuilder,
  });

  @override
  ConsumerState<_CatalogPicker<T>> createState() => _CatalogPickerState<T>();
}

class _CatalogPickerState<T> extends ConsumerState<_CatalogPicker<T>> {
  List<T>? _items;
  ApiException? _failure;
  String _query = '';
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final request = ++_request;
    setState(() {
      _failure = null;
      _items = null;
    });
    try {
      final items = await widget.load(ref, _query);
      if (!mounted || request != _request) return;
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _failure = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final height = MediaQuery.sizeOf(context).height * 0.8;

    Widget body;
    if (_failure != null) {
      body = ErrorView(mensaje: _failure!.message, onReintentar: _fetch);
    } else if (items == null) {
      body = const LoadingView(mensaje: 'Cargando...');
    } else if (items.isEmpty) {
      body = EmptyStateView(
        icono: Icons.search_off_rounded,
        mensaje: _query.isEmpty
            ? widget.emptyMessage
            : 'Nada coincide con «$_query».',
      );
    } else {
      body = ListView.builder(
        itemCount: items.length,
        itemBuilder: (context, i) => widget.itemBuilder(
          context,
          items[i],
          () => Navigator.of(context).pop(items[i]),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SearchBox(
                hint: widget.hint,
                onSearch: (q) {
                  _query = q;
                  _fetch();
                },
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
