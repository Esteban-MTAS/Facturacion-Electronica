import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/datasources/auth_local_data_source.dart';
import '../data/datasources/auth_session_remote_data_source.dart';

import 'auth_providers.dart';

/// Resultado de un intento de terminar una sesión.
class SessionTerminationResult {
  /// La sesión guardada en el almacenamiento seguro fue eliminada.
  final bool localCleared;

  /// Se solicitó la revocación del token en el servidor.
  final bool remoteRequested;

  /// El servidor confirmó la revocación (HTTP 2xx o 401).
  final bool remoteConfirmed;

  /// Quedó registrada una marca persistente de cierre pendiente.
  final bool pendingRecorded;

  const SessionTerminationResult({
    required this.localCleared,
    required this.remoteRequested,
    required this.remoteConfirmed,
    required this.pendingRecorded,
  });

  /// Revocación solicitada pero no confirmada por el servidor.
  bool get remoteUnconfirmed => remoteRequested && !remoteConfirmed;

  /// Ningún mecanismo persistente impide restaurar la sesión: ni se borró
  /// la sesión local ni quedó registrada la marca de cierre pendiente.
  bool get cleanupIncomplete => !localCleared && !pendingRecorded;
}

/// Resultado del procesamiento de una marca de cierre pendiente.
class PendingTerminationResolution {
  /// La marca afectaba a la sesión guardada: esta no debe restaurarse.
  final bool blockedStoredSession;

  /// El cierre pendiente se completó y la marca fue eliminada.
  final bool completed;

  const PendingTerminationResolution({
    required this.blockedStoredSession,
    required this.completed,
  });
}

/// Termina sesiones de forma segura ante fallos de almacenamiento, de red y
/// cierres inesperados de la aplicación.
///
/// Sigue un esquema de escritura anticipada:
/// 1. Registra una marca persistente de cierre pendiente.
/// 2. Elimina la sesión local.
/// 3. Revoca el token en el servidor (si se solicita).
/// 4. Elimina la marca cuando la sesión local ya no existe.
///
/// Si la aplicación se cierra entre los pasos, o el borrado local falla, la
/// marca impide restaurar la sesión y la limpieza se reintenta en el
/// siguiente arranque mediante [resumePending].
class SessionTerminationService {
  final AuthLocalDataSource _local;
  final AuthLogoutRemoteDataSource _remote;
  final void Function(String message)? _log;

  SessionTerminationService({
    required this._local,
    required this._remote,
    this._log,
  });

  Future<SessionTerminationResult> terminate({
    required String token,
    required DateTime expira,
    required bool revokeRemote,
  }) async {
    final normalizedToken = token.trim();
    final hasToken = normalizedToken.isNotEmpty;
    final remoteRequested = revokeRemote && hasToken;

    var markerWritten = false;

    if (hasToken) {
      try {
        await _local.markPendingTermination(
          PendingTermination(
            token: normalizedToken,
            expira: expira,
            remoteConfirmed: !remoteRequested,
          ),
        );
        markerWritten = true;
      } catch (_) {
        _log?.call('[AUTH] No se pudo registrar el cierre pendiente.');
      }
    }

    var localCleared = false;

    try {
      await _local.clearSession();
      localCleared = true;
    } catch (_) {
      _log?.call('[AUTH] No se pudo eliminar la sesión almacenada.');
    }

    var remoteConfirmed = false;

    if (remoteRequested) {
      try {
        await _remote.logout(token: normalizedToken);
        remoteConfirmed = true;
      } catch (_) {
        _log?.call('[AUTH] Revocación remota no confirmada.');
      }
    }

    var pendingRecorded = markerWritten;

    if (markerWritten) {
      if (localCleared) {
        // La sesión ya no existe en el dispositivo: la marca deja de ser
        // necesaria y no debe conservar el token.
        try {
          await _local.clearPendingTermination();
          pendingRecorded = false;
        } catch (_) {
          _log?.call('[AUTH] La marca de cierre se eliminará más tarde.');
        }
      } else if (remoteConfirmed) {
        // Evita reintentar una revocación que el servidor ya confirmó.
        try {
          await _local.markPendingTermination(
            PendingTermination(
              token: normalizedToken,
              expira: expira,
              remoteConfirmed: true,
            ),
          );
        } catch (_) {
          // La marca anterior sigue bloqueando la restauración.
        }
      }
    }

    return SessionTerminationResult(
      localCleared: localCleared,
      remoteRequested: remoteRequested,
      remoteConfirmed: remoteConfirmed,
      pendingRecorded: pendingRecorded,
    );
  }

  /// Procesa una marca de cierre pendiente antes de restaurar.
  ///
  /// [storedToken] es el token de la sesión guardada, si existe. Cuando la
  /// marca le corresponde, esa sesión nunca se restaura: se reintenta una
  /// sola vez la revocación (si no estaba confirmada y el token no expiró) y
  /// la eliminación local.
  Future<PendingTerminationResolution> resumePending({
    required PendingTermination pending,
    required String? storedToken,
  }) async {
    final blocked = storedToken != null && pending.blocks(storedToken);

    var remoteConfirmed =
        pending.remoteConfirmed || pending.isCorrupted || pending.isExpired;

    if (!remoteConfirmed) {
      try {
        await _remote.logout(token: pending.token);
        remoteConfirmed = true;
      } catch (_) {
        _log?.call('[AUTH] Revocación pendiente no confirmada.');
      }
    }

    var localCleared = !blocked;

    if (blocked) {
      try {
        await _local.clearSession();
        localCleared = true;
      } catch (_) {
        _log?.call('[AUTH] La sesión pendiente de cierre sigue almacenada.');
      }
    }

    if (!localCleared) {
      if (remoteConfirmed && !pending.remoteConfirmed) {
        try {
          await _local.markPendingTermination(
            PendingTermination(
              token: pending.token,
              expira: pending.expira,
              remoteConfirmed: true,
            ),
          );
        } catch (_) {
          // La marca anterior sigue bloqueando la restauración.
        }
      }

      return PendingTerminationResolution(
        blockedStoredSession: blocked,
        completed: false,
      );
    }

    try {
      await _local.clearPendingTermination();
    } catch (_) {
      // Sin sesión asociada, la marca restante es inofensiva y se volverá a
      // procesar en el siguiente arranque.
      return PendingTerminationResolution(
        blockedStoredSession: blocked,
        completed: false,
      );
    }

    return PendingTerminationResolution(
      blockedStoredSession: blocked,
      completed: true,
    );
  }
}

final sessionTerminationServiceProvider = Provider<SessionTerminationService>((
  ref,
) {
  return SessionTerminationService(
    local: ref.watch(authLocalDataSourceProvider),
    remote: ref.watch(authLogoutRemoteDataSourceProvider),
    log: kDebugMode ? (message) => debugPrint(message) : null,
  );
});
