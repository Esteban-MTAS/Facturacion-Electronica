import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorageService storage;
  late AuthLocalDataSource dataSource;

  AuthSession createSession({
    String token = 'fake_session_token',
    DateTime? expiration,
  }) {
    return AuthSession(
      token: token,
      expira: expiration ?? DateTime.now().add(const Duration(hours: 1)),
      debeCambiarClave: false,
      usuario: AuthUser(
        id: 'user-001',
        correo: 'prueba@example.com',
        nombre: 'Usuario',
        apellido: 'Prueba',
        matricula: '99999999',
      ),
    );
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});

    storage = FlutterSecureStorageService(const FlutterSecureStorage());

    dataSource = AuthLocalDataSource(storage);
  });

  group('Persistencia de sesión', () {
    test('Guarda y recupera una sesión válida', () async {
      final session = createSession();

      await dataSource.saveSession(session);

      final restored = await dataSource.readSession();

      expect(restored, isNotNull);
      expect(restored!.token, session.token);
      expect(restored.usuario.id, session.usuario.id);
      expect(restored.usuario.correo, session.usuario.correo);
      expect(restored.expira.isAtSameMomentAs(session.expira), isTrue);
      expect(restored.debeCambiarClave, isFalse);
      expect(restored.isValid, isTrue);
    });

    test('Devuelve null cuando no existe una sesión', () async {
      expect(await dataSource.readSession(), isNull);
    });

    test('Elimina una sesión almacenada', () async {
      await dataSource.saveSession(createSession());
      await dataSource.clearSession();

      expect(await dataSource.readSession(), isNull);
      expect(await storage.read(key: AuthLocalDataSource.sessionKey), isNull);
    });

    test('Rechaza el almacenamiento de sesiones expiradas', () async {
      final session = createSession(
        expiration: DateTime.now().subtract(const Duration(hours: 1)),
      );

      await expectLater(
        dataSource.saveSession(session),
        throwsA(isA<StateError>()),
      );
    });

    test('Elimina una sesión que ha expirado', () async {
      await dataSource.saveSession(createSession());

      final stored = await storage.read(key: AuthLocalDataSource.sessionKey);

      final data = jsonDecode(stored!) as Map<String, dynamic>;

      data['expira'] = DateTime.now()
          .subtract(const Duration(hours: 1))
          .toIso8601String();

      await storage.write(
        key: AuthLocalDataSource.sessionKey,
        value: jsonEncode(data),
      );

      expect(await dataSource.readSession(), isNull);
      expect(await storage.read(key: AuthLocalDataSource.sessionKey), isNull);
    });

    test('Elimina información almacenada con formato inválido', () async {
      await storage.write(
        key: AuthLocalDataSource.sessionKey,
        value: 'invalid_json',
      );

      expect(await dataSource.readSession(), isNull);
      expect(await storage.read(key: AuthLocalDataSource.sessionKey), isNull);
    });

    test('Rechaza sesiones sin token', () async {
      await expectLater(
        dataSource.saveSession(createSession(token: '')),
        throwsA(isA<StateError>()),
      );
    });
  });
}
