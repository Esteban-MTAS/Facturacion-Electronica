import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';

import '../../../support/auth_test_doubles.dart';

void main() {
  late ControllableSecureStorage storage;
  late AuthLocalDataSource dataSource;

  setUp(() {
    storage = ControllableSecureStorage();
    dataSource = AuthLocalDataSource(storage);
  });

  group('Marca de cierre pendiente', () {
    test('Guarda y recupera la marca', () async {
      final expira = DateTime.now().add(const Duration(hours: 1));

      await dataSource.markPendingTermination(
        PendingTermination(
          token: fakeToken,
          expira: expira,
          remoteConfirmed: false,
        ),
      );

      final pending = await dataSource.readPendingTermination();

      expect(pending, isNotNull);
      expect(pending!.token, fakeToken);
      expect(pending.expira.isAtSameMomentAs(expira), isTrue);
      expect(pending.remoteConfirmed, isFalse);
      expect(pending.isCorrupted, isFalse);
      expect(pending.isExpired, isFalse);
      expect(pending.blocks(fakeToken), isTrue);
      expect(pending.blocks(fakeOldToken), isFalse);
    });

    test('Usa una clave distinta de la sesión', () async {
      await dataSource.saveSession(fakeSession());

      await dataSource.markPendingTermination(
        PendingTermination(
          token: fakeToken,
          expira: DateTime.now().add(const Duration(hours: 1)),
          remoteConfirmed: true,
        ),
      );

      expect(storage.values.keys, hasLength(2));

      await dataSource.clearPendingTermination();

      expect(await dataSource.readPendingTermination(), isNull);
      expect(await dataSource.readSession(), isNotNull);
    });

    test('Una marca corrupta bloquea cualquier sesión', () async {
      await storage.write(
        key: AuthLocalDataSource.pendingTerminationKey,
        value: '{"token": 42}',
      );

      final pending = await dataSource.readPendingTermination();

      expect(pending, isNotNull);
      expect(pending!.isCorrupted, isTrue);
      expect(pending.blocks(fakeToken), isTrue);
      expect(pending.blocks(fakeOldToken), isTrue);
    });

    test('Rechaza una marca sin token', () async {
      expect(
        () => dataSource.markPendingTermination(
          PendingTermination(
            token: '  ',
            expira: DateTime.now(),
            remoteConfirmed: true,
          ),
        ),
        throwsStateError,
      );

      expect(storage.values, isEmpty);
    });
  });
}
