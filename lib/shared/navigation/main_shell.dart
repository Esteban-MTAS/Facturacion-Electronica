import 'package:flutter/material.dart';

import '../widgets/empty_state_view.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _indice = 0;

  static const _tabs = [
    (icono: Icons.dashboard_outlined, etiqueta: 'Dashboard'),
    (icono: Icons.people_outline, etiqueta: 'Clientes'),
    (icono: Icons.inventory_2_outlined, etiqueta: 'Productos'),
    (icono: Icons.receipt_long_outlined, etiqueta: 'Facturas'),
    (icono: Icons.person_outline, etiqueta: 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyStateView(
        icono: _tabs[_indice].icono,
        mensaje: '${_tabs[_indice].etiqueta} — próximamente',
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
