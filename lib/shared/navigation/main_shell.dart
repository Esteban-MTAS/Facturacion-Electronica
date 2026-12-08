import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/application/auth_route_guard.dart';
import '../../features/auth/presentation/widgets/logout_confirmation.dart';
import '../../features/clientes/presentation/screens/clientes_list_screen.dart';
import '../../features/location/presentation/location_routes.dart';
import '../../features/videos/presentation/video_routes.dart';
import '../widgets/empty_state_view.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});
  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const _dashboard = 0;
  static const _clientes = 1;
  static const _facturas = 3;
  static const _perfil = 4;

  int _indice = 0;

  static const _tabs = [
    (icono: Icons.dashboard_outlined, etiqueta: 'Dashboard'),
    (icono: Icons.people_outline, etiqueta: 'Clientes'),
    (icono: Icons.inventory_2_outlined, etiqueta: 'Productos'),
    (icono: Icons.receipt_long_outlined, etiqueta: 'Facturas'),
    (icono: Icons.person_outline, etiqueta: 'Perfil'),
  ];

  Future<void> _cerrarSesion() async {
    if (!await confirmLogout(context)) return;

    // AuthRouteGuard redirige al login cuando la sesión deja de estar activa.
    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final tab = _tabs[_indice];

    // PROVISIONAL hasta PER-001 (Charleny): la pestaña Perfil solo muestra la
    // cuenta activa y da acceso al cambio de contraseña (AUTH-003) y al
    // logout. PER-001 puede mover estas acciones a su pantalla usando
    // `context.push(AuthRoutes.accountPassword)` y `confirmLogout`.
    final correo = ref.watch(
      authControllerProvider.select((state) => state.user?.correo),
    );

    // Fondo claro: iconos oscuros en la barra de estado. Sin esto se hereda
    // el estilo claro de las pantallas de autenticación (cabecera oscura).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: _indice == _perfil
              ? _PerfilProvisional(
                  icono: tab.icono,
                  correo: correo,
                  onCambiarClave: () =>
                      context.push(AuthRoutes.accountPassword),
                  onCerrarSesion: _cerrarSesion,
                )
              : _indice == _clientes
              // CLI-001 (Charleny): lista de clientes.
              ? const ClientesListScreen()
              : _indice == _dashboard
              // PROVISIONAL hasta DASH-001 (Esteban): acceso a los videos
              // (COM-002). El menú de contenido (noticias, videos, foro) se
              // acordará con COM-001 y COM-003 (Charleny).
              ? EmptyStateView(
                  icono: tab.icono,
                  mensaje: '${tab.etiqueta} — próximamente',
                  textoAccion: 'Ver videos de facturación',
                  onAccion: () => context.push(VideoRoutes.catalog),
                )
              : _indice == _facturas
              // PROVISIONAL hasta FAC-001 (Esteban): comprobación del permiso
              // y del GPS (FAC-002). La tarjeta de ubicación pasará al
              // formulario de la factura.
              ? EmptyStateView(
                  icono: tab.icono,
                  mensaje: '${tab.etiqueta} — próximamente',
                  textoAccion: 'Comprobar ubicación (GPS)',
                  onAccion: () => context.push(LocationRoutes.check),
                )
              : EmptyStateView(
                  icono: tab.icono,
                  mensaje: '${tab.etiqueta} — próximamente',
                ),
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _indice,
          onTap: (i) => setState(() => _indice = i),
          items: [
            for (final t in _tabs)
              BottomNavigationBarItem(icon: Icon(t.icono), label: t.etiqueta),
          ],
        ),
      ),
    );
  }
}

/// Pestaña Perfil provisional (ver comentario en [MainShell]).
class _PerfilProvisional extends StatelessWidget {
  final IconData icono;
  final String? correo;
  final VoidCallback onCambiarClave;
  final VoidCallback onCerrarSesion;

  const _PerfilProvisional({
    required this.icono,
    required this.correo,
    required this.onCambiarClave,
    required this.onCerrarSesion,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                icono,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              if (correo != null) ...[
                Text(
                  'Sesión iniciada como',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium,
                ),
                Text(
                  correo!,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
              ],
              Text(
                'Perfil — próximamente',
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: onCambiarClave,
                icon: const Icon(Icons.lock_reset_rounded),
                label: const Text('Cambiar contraseña'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onCerrarSesion,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
