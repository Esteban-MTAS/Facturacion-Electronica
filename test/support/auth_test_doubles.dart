// Dobles de prueba compartidos para AUTH-002.
//
// Todos los tokens y datos son ficticios: no corresponden a credenciales
// reales del servidor.

import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:facturacion_electronica/core/config/api_config.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';

const fakeToken = '20240000.token_simulado';
const fakeOldToken = '20240000.token_anterior';

/// Clave temporal ficticia de `POST /auth/reset` (AUTH-003).
const fakeTemporaryPassword = 'TmpSim42';

AuthSession fakeSession({
  String token = fakeToken,
  Duration validFor = const Duration(hours: 1),
  bool debeCambiarClave = false,
}) {
  return AuthSession(
    token: token,
    expira: DateTime.now().add(validFor),
    debeCambiarClave: debeCambiarClave,
    usuario: const AuthUser(
      id: 'usuario-001',
      correo: 'prueba@example.com',
      nombre: 'Usuario',
      apellido: 'Prueba',
      matricula: '20240000',
    ),
  );
}

/// Almacenamiento en memoria con fallos configurables por operación y clave.
///
/// Se puede compartir entre varios `ProviderContainer` para simular un
/// reinicio de la aplicación conservando el almacenamiento.
class ControllableSecureStorage implements SecureStorageService {
  final Map<String, String> values = {};

  bool failAllWrites = false;
  bool failAllReads = false;
  bool failAllDeletes = false;

  final Set<String> failDeleteKeys = {};

  final List<String> writes = [];
  final List<String> deletes = [];

  @override
  Future<void> write({required String key, required String value}) async {
    writes.add(key);

    if (failAllWrites) {
      throw StateError('Error simulado de escritura.');
    }

    values[key] = value;
  }

  @override
  Future<String?> read({required String key}) async {
    if (failAllReads) {
      throw StateError('Error simulado de lectura.');
    }

    return values[key];
  }

  @override
  Future<void> delete({required String key}) async {
    deletes.add(key);

    if (failAllDeletes || failDeleteKeys.contains(key)) {
      throw StateError('Error simulado de eliminación.');
    }

    values.remove(key);
  }
}

class RecordedRequest {
  final String method;
  final String path;
  final String? authorization;
  final bool explicitTokenInExtra;
  final bool explicitSession;
  final String? globalTokenAtSend;

  const RecordedRequest({
    required this.method,
    required this.path,
    required this.authorization,
    required this.explicitTokenInExtra,
    required this.explicitSession,
    required this.globalTokenAtSend,
  });
}

/// Adaptador HTTP que registra las solicitudes y responde según la ruta.
class RecordingAdapter implements HttpClientAdapter {
  final List<RecordedRequest> requests = [];

  /// Permite registrar el token global en el instante del envío.
  String? Function()? readGlobalToken;

  /// Código HTTP por ruta; por defecto 200.
  final Map<String, int> statusByPath = {};

  /// Simula ausencia de conexión.
  bool failConnection = false;

  int? retryAfter;

  Completer<void>? gate;
  Completer<void> started = Completer<void>();

  List<RecordedRequest> requestsTo(String path) {
    return requests.where((request) => request.path == path).toList();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      RecordedRequest(
        method: options.method,
        path: options.path,
        authorization:
            options.headers[ApiConfig.authorizationHeader] as String?,
        explicitTokenInExtra: options.extra.containsKey(
          ApiAuth.explicitTokenKey,
        ),
        explicitSession: options.extra[ApiAuth.explicitSessionKey] == true,
        globalTokenAtSend: readGlobalToken?.call(),
      ),
    );

    if (!started.isCompleted) {
      started.complete();
    }

    final pending = gate;

    if (pending != null) {
      await pending.future;
    }

    if (failConnection) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Sin conexión simulada.',
      );
    }

    final status = statusByPath[options.path] ?? 200;

    return ResponseBody.fromString(
      status >= 200 && status < 300
          ? '{"ok":true}'
          : '{"ok":false,"error":"Error simulado"}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        if (retryAfter != null) 'retry-after': ['$retryAfter'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
