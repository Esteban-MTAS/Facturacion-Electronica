import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/clientes/application/cliente_providers.dart';
import 'package:facturacion_electronica/features/clientes/application/clientes_controller.dart';

import '../../../support/cliente_test_doubles.dart';

void main() {
  late FakeClienteRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeClienteRepository();
    container = ProviderContainer(
      // Sin reintentos automáticos: el error debe llegar tal cual.
      retry: (_, _) => null,
      overrides: [clienteRepositoryProvider.overrideWithValue(repository)],
    );
  });

  tearDown(() => container.dispose());

  ClientesController notifier() =>
      container.read(clientesControllerProvider.notifier);

  test('carga inicial correcta', () async {
    expect(container.read(clientesControllerProvider).isLoading, isTrue);

    final lista = await container.read(clientesControllerProvider.future);

    expect(lista.map((c) => c.id), ['1', '2']);
  });

  test('lista vacía', () async {
    repository.clientes = [];

    expect(await container.read(clientesControllerProvider.future), isEmpty);
  });

  test('error inicial queda en estado de error', () async {
    repository.failure = const ApiException(message: 'Sin conexión');
    container.listen(clientesControllerProvider, (_, _) {});

    await expectLater(
      container.read(clientesControllerProvider.future),
      throwsA(isA<ApiException>()),
    );
    expect(container.read(clientesControllerProvider).hasError, isTrue);
  });

  test('buscar pide al servidor con el texto recortado', () async {
    await container.read(clientesControllerProvider.future);

    await notifier().buscar('  ana ');

    expect(repository.ultimaBusqueda, 'ana');
    expect(
      container.read(clientesControllerProvider).value!.map((c) => c.nombre),
      ['Ana Pérez'],
    );
    expect(notifier().busqueda, 'ana');
  });

  test('crear agrega el cliente a la lista', () async {
    await container.read(clientesControllerProvider.future);

    await notifier().crear(nombre: 'Nuevo', rncCedula: '');

    final lista = container.read(clientesControllerProvider).value!;
    expect(lista.length, 3);
    expect(lista.last.nombre, 'Nuevo');
  });

  test('crear con error relanza y no altera la lista', () async {
    await container.read(clientesControllerProvider.future);
    repository.failure = const ApiException(
      message: 'El RNC ya existe',
      statusCode: 409,
    );

    await expectLater(
      notifier().crear(nombre: 'Nuevo', rncCedula: '131880681'),
      throwsA(isA<ApiException>()),
    );
    expect(container.read(clientesControllerProvider).value!.length, 2);
  });

  test('actualizar reemplaza solo ese cliente', () async {
    await container.read(clientesControllerProvider.future);

    await notifier().actualizar(id: '2', nombre: 'Ana María', rncCedula: '');

    final lista = container.read(clientesControllerProvider).value!;
    expect(lista.map((c) => c.nombre), ['EMPRESA EJEMPLO SRL', 'Ana María']);
  });

  test('eliminar quita el cliente', () async {
    await container.read(clientesControllerProvider.future);

    await notifier().eliminar('1');

    expect(container.read(clientesControllerProvider).value!.map((c) => c.id), [
      '2',
    ]);
  });

  test('eliminar con error conserva la lista', () async {
    await container.read(clientesControllerProvider.future);
    repository.failure = const ApiException(message: 'No encontrado');

    await expectLater(notifier().eliminar('1'), throwsA(isA<ApiException>()));
    expect(container.read(clientesControllerProvider).value!.length, 2);
  });

  test('refrescar con error conserva la lista y relanza', () async {
    await container.read(clientesControllerProvider.future);
    repository.failure = const ApiException(
      message: 'Demasiadas solicitudes',
      statusCode: 429,
    );

    await expectLater(notifier().refrescar(), throwsA(isA<ApiException>()));

    final state = container.read(clientesControllerProvider);
    expect(state.hasError, isFalse);
    expect(state.value!.length, 2);
  });
}
