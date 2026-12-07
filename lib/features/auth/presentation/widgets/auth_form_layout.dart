import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_header.dart';

/// Estructura común de las pantallas de autenticación de UI-001: cabecera
/// azul con degradado y tarjeta superpuesta.
///
/// Conserva el diseño original y añade:
/// - color de superficie del tema en lugar de un blanco fijo;
/// - ancho máximo para tabletas y orientación horizontal;
/// - cierre del teclado al desplazar;
/// - iconos claros en la barra de estado sobre la cabecera azul.
class AuthFormLayout extends StatelessWidget {
  static const double maxCardWidth = 480;

  final String titulo;
  final String subtitulo;
  final Widget child;

  const AuthFormLayout({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(titulo: titulo, subtitulo: subtitulo),
              Transform.translate(
                offset: const Offset(0, -28),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: maxCardWidth),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
