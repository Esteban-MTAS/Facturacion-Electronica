import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/widgets/logout_confirmation.dart';
import '../widgets/empty_state_view.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});
  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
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

    // El perfil completo pertenece a PER-001; mientras tanto, la pestaña
    // muestra la cuenta activa y permite cerrar la sesión.
    final correo = ref.watch(
      authControllerProvider.select((state) => state.user?.correo),
    );

    return Scaffold(
      body: SafeArea(
        child: _indice == _perfil
            ? EmptyStateView(
                icono: tab.icono,
                mensaje: correo == null
                    ? '${tab.etiqueta} — próximamente'
                    : 'Sesión iniciada como\n$correo\n\n'
                          '${tab.etiqueta} — próximamente',
                textoAccion: 'Cerrar sesión',
                onAccion: _cerrarSesion,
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
    );
  }
}
