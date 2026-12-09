import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_theme.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/app_feedback.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/search_box.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../invoices/domain/decimal_amount.dart';
import '../../application/product_providers.dart';
import '../../domain/entities/product.dart';
import '../product_routes.dart';

/// Catálogo de productos y servicios con búsqueda (PRO-001).
class ProductsListScreen extends ConsumerStatefulWidget {
  const ProductsListScreen({super.key});

  @override
  ConsumerState<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends ConsumerState<ProductsListScreen> {
  bool _searching = false;

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _delete(Product product) async {
    final ok = await confirmAction(
      context,
      title: 'Eliminar producto',
      message:
          '¿Eliminar "${product.nombre}"? Las facturas ya emitidas no cambian.',
      confirmLabel: 'Eliminar',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await ref.read(productsControllerProvider.notifier).delete(product.id);
      if (mounted) showAppMessage(context, 'Producto eliminado.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsControllerProvider);
    final count = products.value?.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: GradientFab(
        label: 'Nuevo producto',
        icon: Icons.add_rounded,
        onPressed: () => context.push(ProductRoutes.create),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeader(
            title: 'Productos',
            subtitle: count == null
                ? null
                : _searching
                ? '$count resultados'
                : (count == 1 ? '1 producto' : '$count productos'),
            actions: [
              IconTile(
                icon: Icons.inventory_2_rounded,
                color: AppSection.products.color,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: SearchBox(
              hint: 'Buscar por nombre, código o descripción',
              onSearch: (q) {
                setState(() => _searching = q.isNotEmpty);
                _run(
                  () => ref.read(productsControllerProvider.notifier).search(q),
                );
              },
            ),
          ),
          Expanded(
            child: products.when(
              loading: () =>
                  const LoadingView(mensaje: 'Cargando productos...'),
              error: (error, _) => ErrorView(
                mensaje: error is ApiException
                    ? error.message
                    : 'No se pudieron cargar los productos.',
                onReintentar: () => _run(
                  () => ref.read(productsControllerProvider.notifier).refresh(),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return _searching
                      ? const EmptyStateView(
                          icono: Icons.search_off_rounded,
                          mensaje: 'Ningún producto coincide. Prueba con otro nombre o código.',
                        )
                      : EmptyStateView(
                          icono: Icons.inventory_2_outlined,
                          mensaje: 'Tu catálogo está vacío. Agrega los productos y servicios que vendes.',
                          textoAccion: 'Agregar producto',
                          onAccion: () => context.push(ProductRoutes.create),
                        );
                }
                return RefreshIndicator(
                  onRefresh: () => _run(
                    () =>
                        ref.read(productsControllerProvider.notifier).refresh(),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, i) => ProductTile(
                      product: list[i],
                      onTap: () => context.push(
                        ProductRoutes.edit(list[i].id),
                        extra: list[i],
                      ),
                      trailing: IconButton(
                        tooltip: 'Eliminar ${list[i].nombre}',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: AppPalette.of(context).danger,
                        ),
                        onPressed: () => _delete(list[i]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de un producto: también la usa el selector de la factura.
class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final Widget? trailing;

  const ProductTile({
    super.key,
    required this.product,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [
      if (product.codigo != null) product.codigo!,
      product.tasaItbis == 0 ? 'Exento' : 'ITBIS ${product.tasaItbis} %',
      if (product.categoria != null) product.categoria!,
      if (!product.activo) 'Inactivo',
    ].join('  ·  ');

    return SoftCard(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, trailing == null ? 14 : 4, 12),
          child: Row(
            children: [
              IconTile(
                icon: product.esServicio
                    ? Icons.handyman_rounded
                    : Icons.inventory_2_rounded,
                color: product.esServicio
                    ? AppSection.forum.color
                    : AppSection.products.color,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                DecimalAmount.money(product.precio),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
