import 'dart:async';

import 'package:flutter/widgets.dart';

/// Comprueba la sesión cuando la aplicación regresa del segundo plano.
///
/// Mientras la aplicación está suspendida, el temporizador de expiración
/// puede no ejecutarse a tiempo; al volver a primer plano se revisa la
/// expiración local. No se consulta la API en cada reanudación: la
/// revocación en el servidor se detecta con el HTTP 401 global.
class AuthLifecycleObserver with WidgetsBindingObserver {
  final Future<void> Function() onResumed;

  AuthLifecycleObserver({required this.onResumed});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(onResumed());
    }
  }
}
