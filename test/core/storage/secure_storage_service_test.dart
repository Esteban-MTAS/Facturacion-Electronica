import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorageService service;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});

    service = FlutterSecureStorageService(const FlutterSecureStorage());
  });

  group('Almacenamiento seguro', () {
    test('Guarda y recupera un valor', () async {
      await service.write(key: 'test_token', value: 'fake_session_token');

      final value = await service.read(key: 'test_token');

      expect(value, 'fake_session_token');
    });

    test('Devuelve null cuando no existe la clave', () async {
      final value = await service.read(key: 'unknown_key');

      expect(value, isNull);
    });

    test('Actualiza un valor existente', () async {
      await service.write(key: 'test_token', value: 'old_token');

      await service.write(key: 'test_token', value: 'new_token');

      expect(await service.read(key: 'test_token'), 'new_token');
    });

    test('Elimina correctamente un valor', () async {
      await service.write(key: 'test_token', value: 'fake_session_token');

      await service.delete(key: 'test_token');

      expect(await service.read(key: 'test_token'), isNull);
    });

    test('Eliminar una clave inexistente no genera error', () async {
      await service.delete(key: 'unknown_key');

      expect(await service.read(key: 'unknown_key'), isNull);
    });
  });
}
