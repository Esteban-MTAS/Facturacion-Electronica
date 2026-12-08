// EXT-001: controladores de tasas y Mi empresa, y la política sin reintentos
// automáticos de Riverpod (QA-001). Solo dobles en memoria.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/app/app.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/company/application/company_providers.dart';
import 'package:facturacion_electronica/features/company/domain/company.dart';
import 'package:facturacion_electronica/features/rates/application/rates_providers.dart';
import 'package:facturacion_electronica/shared/media/device_services.dart';

import '../../support/module_test_doubles.dart';

const _failure = ApiException(message: 'Servicio no disponible.');

void main() {
  late ModuleTestDoubles doubles;
  late ProviderContainer container;

  setUp(() {
    doubles = ModuleTestDoubles();
    container = ProviderContainer(
      retry: noAutomaticRetry,
      overrides: doubles.overrides,
    );
  });

  tearDown(() => container.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('RatesController', () {
    test('carga las tasas una vez al empezar', () async {
      container.listen(ratesControllerProvider, (_, _) {});
      await settle();
      await settle();

      final state = container.read(ratesControllerProvider);
      expect(state.loading, isFalse);
      expect(state.rates!.monedas, ['DOP', 'EUR', 'JPY', 'USD']);
      expect(doubles.rates.fetches, 1);
    });

    test('valida el monto y las monedas antes de llamar a la API', () async {
      container.listen(ratesControllerProvider, (_, _) {});
      final controller = container.read(ratesControllerProvider.notifier);

      for (final (text, de, a) in [
        ('', 'USD', 'DOP'),
        ('0', 'USD', 'DOP'),
        ('abc', 'USD', 'DOP'),
        ('10.555', 'USD', 'DOP'),
        ('100', 'USD', 'USD'),
      ]) {
        await controller.convert(amountText: text, de: de, a: a);
        expect(
          container.read(ratesControllerProvider).conversionError,
          isNotNull,
          reason: '«$text» $de→$a',
        );
      }
      expect(doubles.rates.conversions, isEmpty);
    });

    test(
      'convierte con el monto en centésimas y guarda el resultado',
      () async {
        container.listen(ratesControllerProvider, (_, _) {});
        await container
            .read(ratesControllerProvider.notifier)
            .convert(amountText: '100,50', de: 'USD', a: 'DOP');

        final state = container.read(ratesControllerProvider);
        expect(doubles.rates.conversions.single, (10050, 'USD', 'DOP'));
        expect(state.conversion!.resultado, 6131.58);
        expect(state.conversionError, isNull);
      },
    );

    test('un error de la API se muestra y no se reintenta', () async {
      doubles.rates.failure = _failure;
      container.listen(ratesControllerProvider, (_, _) {});
      await settle();
      await settle();

      final state = container.read(ratesControllerProvider);
      expect(state.failure, _failure);
      expect(doubles.rates.fetches, 1);
    });
  });

  group('CompanyController', () {
    test('guarda los datos y actualiza el estado', () async {
      container.listen(companyControllerProvider, (_, _) {});
      await settle();
      await container
          .read(companyControllerProvider.notifier)
          .save(const CompanyInput(nombre: 'Duo 404 SRL'));

      final state = container.read(companyControllerProvider);
      expect(state.company!.configurada, isTrue);
      expect(state.company!.nombre, 'Duo 404 SRL');
      expect(state.saving, isFalse);
    });

    test('al guardar relanza el error de la API', () async {
      container.listen(companyControllerProvider, (_, _) {});
      await settle();
      doubles.company.failure = _failure;

      await expectLater(
        container
            .read(companyControllerProvider.notifier)
            .save(const CompanyInput(nombre: 'Duo 404 SRL')),
        throwsA(_failure),
      );
      expect(container.read(companyControllerProvider).saving, isFalse);
    });

    test('sube el logo y vuelve a leer la empresa', () async {
      container.listen(companyControllerProvider, (_, _) {});
      await settle();
      await container
          .read(companyControllerProvider.notifier)
          .uploadLogo(
            const PickedImage(bytes: [1, 2, 3], filename: 'logo.jpg'),
          );

      expect(doubles.company.logoUploads, ['logo.jpg']);
      expect(
        container.read(companyControllerProvider).company!.logoUrl,
        'https://ejemplo.test/logo.png',
      );
      expect(doubles.company.fetches, 2);
    });

    test('rechaza un logo de más de 6 MB sin llamar a la API', () async {
      container.listen(companyControllerProvider, (_, _) {});
      await settle();

      await expectLater(
        container
            .read(companyControllerProvider.notifier)
            .uploadLogo(
              PickedImage(
                bytes: List.filled(CompanyLimits.logoMaxBytes + 1, 0),
                filename: 'grande.jpg',
              ),
            ),
        throwsA(isA<ApiException>()),
      );
      expect(doubles.company.logoUploads, isEmpty);
    });
  });

  test(
    'Sin reintentos automáticos: un provider que falla se llama una vez',
    () async {
      var calls = 0;
      final failing = FutureProvider<int>((ref) async {
        calls++;
        throw _failure;
      });
      container.listen(failing, (_, _) {});

      // Riverpod reintentaría a los 200 ms; se espera más que eso.
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(calls, 1);
      expect(container.read(failing).error, _failure);
    },
  );
}
