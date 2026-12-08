import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/clientes/presentation/screens/clientes_list_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/invoices/presentation/screens/invoice_list_screen.dart';
import '../../features/products/presentation/screens/products_list_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';

/// Pantalla principal con las cinco pestañas de la aplicación.
///
/// - Dashboard (DASH-001): resumen, gráfico y accesos al contenido.
/// - Facturas (HIS-001): «Mis facturas» y «Nueva factura».
/// - Clientes (CLI-001) y Productos (PRO-001).
/// - Perfil (PER-001): foto, contenido, herramientas y cuenta.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _indice = 0;

  static const _tabs = [
    (
      icono: Icons.dashboard_outlined,
      activo: Icons.dashboard_rounded,
      etiqueta: 'Dashboard',
    ),
    (
      icono: Icons.receipt_long_outlined,
      activo: Icons.receipt_long_rounded,
      etiqueta: 'Facturas',
    ),
    (
      icono: Icons.people_outline,
      activo: Icons.people_rounded,
      etiqueta: 'Clientes',
    ),
    (
      icono: Icons.inventory_2_outlined,
      activo: Icons.inventory_2_rounded,
      etiqueta: 'Productos',
    ),
    (
      icono: Icons.person_outline,
      activo: Icons.person_rounded,
      etiqueta: 'Perfil',
    ),
  ];

  Widget _page(int index) => switch (index) {
    0 => const DashboardScreen(),
    1 => const InvoiceListScreen(),
    2 => const ClientesListScreen(),
    3 => const ProductsListScreen(),
    _ => const ProfileScreen(),
  };

  @override
  Widget build(BuildContext context) {
    // Fondo claro: iconos oscuros en la barra de estado. Sin esto se hereda
    // el estilo claro de las pantallas de autenticación (cabecera oscura).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(child: _page(_indice)),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _indice,
          onTap: (i) => setState(() => _indice = i),
          items: [
            for (final t in _tabs)
              BottomNavigationBarItem(
                icon: Icon(t.icono),
                activeIcon: Icon(t.activo),
                label: t.etiqueta,
              ),
          ],
        ),
      ),
    );
  }
}
