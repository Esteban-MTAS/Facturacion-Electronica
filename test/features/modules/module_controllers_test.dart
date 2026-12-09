import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_history_controller.dart';
import 'package:facturacion_electronica/features/products/application/product_providers.dart';
import 'package:facturacion_electronica/features/products/domain/entities/product.dart';
import 'package:facturacion_electronica/features/products/presentation/screens/product_form_screen.dart';

import '../../support/module_test_doubles.dart';

void main() {
  late ModuleTestDoubles doubles;
  late ProviderContainer container;

  setUp(() {
    doubles = ModuleTestDoubles();
    container = ProviderContainer(overrides: doubles.overrides);
  });

  tearDown(() => container.dispose());

  group('ProductsController', () {
    test('carga, busca, crea ordenado, edita y elimina', () async {
      final notifier = container.read(productsControllerProvider.notifier);
      expect(
        await container.read(productsControllerProvider.future),
        hasLength(2),
      );

      await notifier.search('  srv ');
      expect(doubles.products.lastQuery, 'srv');
      expect(
        container.read(productsControllerProvider).requireValue.single.id,
        'p2',
      );

      await notifier.search('');
      await notifier.create(const ProductInput(nombre: 'Agua', precio: 2500));
      expect(
        container
            .read(productsControllerProvider)
            .requireValue
            .map((p) => p.nombre)
            .first,
        'Agua',
      );

      await notifier.edit(
        'p1',
        const ProductInput(nombre: 'Café 2 lb', precio: 90000),
      );
      expect(
        container
            .read(productsControllerProvider)
            .requireValue
            .any((p) => p.nombre == 'Café 2 lb'),
        isTrue,
      );

      await notifier.delete('p2');
      expect(doubles.products.deleted, ['p2']);
      expect(
        container
            .read(productsControllerProvider)
            .requireValue
            .any((p) => p.id == 'p2'),
        isFalse,
      );
    });

    test('un fallo al refrescar conserva la lista y avisa', () async {
      final notifier = container.read(productsControllerProvider.notifier);
      await container.read(productsControllerProvider.future);

      doubles.products.failure = const ApiException(message: 'Sin conexión');
      await expectLater(notifier.refresh(), throwsA(isA<ApiException>()));
      expect(
        container.read(productsControllerProvider).requireValue,
        hasLength(2),
      );
    });
  });

  group('ProductValidators', () {
    test('nombre y precio', () {
      expect(ProductValidators.name(''), isNotNull);
      expect(ProductValidators.name('Café'), isNull);
      expect(ProductValidators.price(''), isNotNull);
      expect(ProductValidators.price('0'), isNotNull);
      expect(ProductValidators.price('10.555'), isNotNull);
      expect(ProductValidators.price('abc'), isNotNull);
      expect(ProductValidators.price('850.50'), isNull);
    });
  });

  group('InvoiceListController', () {
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('carga la primera página y pagina sin duplicados', () async {
      doubles.history.invoices = [
        for (var i = 0; i < 25; i++) sampleRecord(id: 'f$i', ncf: 'E32$i'),
      ];
      container.read(invoiceListControllerProvider);
      await settle();
      await settle();

      var state = container.read(invoiceListControllerProvider);
      expect(state.facturas, hasLength(20));
      expect(state.hasMore, isTrue);

      await container.read(invoiceListControllerProvider.notifier).loadMore();
      state = container.read(invoiceListControllerProvider);
      expect(state.facturas, hasLength(25));
      expect(state.hasMore, isFalse);
      expect(state.facturas.map((f) => f.id).toSet(), hasLength(25));
    });

    test('un error queda en el estado sin reintentos automáticos', () async {
      doubles.history.failure = const ApiException(message: 'Sin conexión');
      container.read(invoiceListControllerProvider);
      await settle();
      await settle();

      final state = container.read(invoiceListControllerProvider);
      expect(state.failure?.message, 'Sin conexión');
      expect(state.loading, isFalse);
      expect(doubles.history.pageCalls, 1);
    });
  });
}
