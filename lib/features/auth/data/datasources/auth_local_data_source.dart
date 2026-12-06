import 'dart:convert';

import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/auth_session.dart';
import '../models/user_model.dart';

class AuthLocalDataSource {
  static const sessionKey = 'auth.session.v1';
  static const pendingTerminationKey = 'auth.session.revoked.v1';

  final SecureStorageService _storage;

  AuthLocalDataSource(this._storage);

  Future<void> saveSession(AuthSession session) async {
    if (!session.isValid || session.token.trim().isEmpty) {
      throw StateError('No se puede guardar una sesión inválida.');
    }

    final user = session.usuario;

    final data = {
      'token': session.token,
      'expira': session.expira.toUtc().toIso8601String(),
      'debe_cambiar_clave': session.debeCambiarClave,
      'usuario': {
        'id': user.id,
        'correo': user.correo,
        'nombre': user.nombre,
        'apellido': user.apellido,
        'matricula': user.matricula,
        'creado': user.creado?.toIso8601String(),
        'ultimo_login': user.ultimoLogin?.toIso8601String(),
        'foto_url': user.fotoUrl,
      },
    };

    await _storage.write(key: sessionKey, value: jsonEncode(data));
  }

  Future<AuthSession?> readSession() async {
    final stored = await _storage.read(key: sessionKey);

    if (stored == null) {
      return null;
    }

    AuthSession session;

    try {
      final data = jsonDecode(stored) as Map<String, dynamic>;

      session = AuthSession(
        token: data['token'] as String,
        expira: DateTime.parse(data['expira'] as String),
        debeCambiarClave: data['debe_cambiar_clave'] as bool,
        usuario: UserModel.fromJson(data['usuario'] as Map<String, dynamic>),
      );
    } on FormatException {
      await clearSession();
      return null;
    } on TypeError {
      await clearSession();
      return null;
    }

    if (!session.isValid || session.token.trim().isEmpty) {
      await clearSession();
      return null;
    }

    return session;
  }

  Future<void> clearSession() {
    return _storage.delete(key: sessionKey);
  }

  /// Registra de forma persistente que el cierre de [token] está pendiente.
  ///
  /// Mientras exista esta marca, una sesión guardada con el mismo token no
  /// puede restaurarse, aunque su eliminación local haya fallado o la
  /// aplicación se haya cerrado inesperadamente durante el logout.
  Future<void> markPendingTermination(PendingTermination pending) async {
    if (pending.token.trim().isEmpty) {
      throw StateError('No se puede registrar un cierre sin token.');
    }

    final data = {
      'token': pending.token,
      'expira': pending.expira.toUtc().toIso8601String(),
      'remote_confirmed': pending.remoteConfirmed,
    };

    await _storage.write(key: pendingTerminationKey, value: jsonEncode(data));
  }

  /// Devuelve la marca de cierre pendiente, o `null` si no existe.
  ///
  /// Una marca corrupta no puede asociarse a ningún token, por lo que se
  /// trata como "bloquear todo": se devuelve una marca sin token que impide
  /// restaurar cualquier sesión hasta completar la limpieza.
  Future<PendingTermination?> readPendingTermination() async {
    final stored = await _storage.read(key: pendingTerminationKey);

    if (stored == null) {
      return null;
    }

    try {
      final data = jsonDecode(stored) as Map<String, dynamic>;

      return PendingTermination(
        token: data['token'] as String,
        expira: DateTime.parse(data['expira'] as String),
        remoteConfirmed: data['remote_confirmed'] as bool,
      );
    } on FormatException {
      return PendingTermination.corrupted();
    } on TypeError {
      return PendingTermination.corrupted();
    }
  }

  Future<void> clearPendingTermination() {
    return _storage.delete(key: pendingTerminationKey);
  }
}

/// Cierre de sesión que no pudo completarse y debe reintentarse.
class PendingTermination {
  final String token;
  final DateTime expira;
  final bool remoteConfirmed;

  const PendingTermination({
    required this.token,
    required this.expira,
    required this.remoteConfirmed,
  });

  /// Marca ilegible: bloquea la restauración de cualquier sesión.
  factory PendingTermination.corrupted() {
    return PendingTermination(
      token: '',
      expira: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      remoteConfirmed: true,
    );
  }

  bool get isCorrupted => token.isEmpty;

  bool get isExpired => !DateTime.now().isBefore(expira);

  /// Indica si la marca afecta a la sesión guardada con [sessionToken].
  bool blocks(String sessionToken) {
    return isCorrupted || token.trim() == sessionToken.trim();
  }
}
