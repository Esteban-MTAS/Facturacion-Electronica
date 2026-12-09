import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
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
      icono: Icons.space_dashboard_rounded,
      etiqueta: 'Dashboard',
      seccion: AppSection.dashboard,
    ),
    (
      icono: Icons.receipt_long_rounded,
      etiqueta: 'Facturas',
      seccion: AppSection.invoices,
    ),
    (
      icono: Icons.groups_rounded,
      etiqueta: 'Clientes',
      seccion: AppSection.clients,
    ),
    (
      icono: Icons.inventory_2_rounded,
      etiqueta: 'Productos',
      seccion: AppSection.products,
    ),
    (
      icono: Icons.person_rounded,
      etiqueta: 'Perfil',
      seccion: AppSection.profile,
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
    final p = AppPalette.of(context);
    // Los iconos de la barra de estado siguen el modo claro u oscuro; sin
    // esto se hereda el estilo de las pantallas de autenticación.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.overlayStyle,
      child: Scaffold(
        body: SafeArea(bottom: false, child: _page(_indice)),
        bottomNavigationBar: _SoftNavBar(
          current: _indice,
          onSelect: (i) => setState(() => _indice = i),
        ),
      ),
    );
  }
}

/// Barra inferior: cada pestaña con su color; la activa se eleva en un
/// cuadro con el degradado principal, un poco inclinado.
class _SoftNavBar extends StatelessWidget {
  final int current;
  final ValueChanged<int> onSelect;

  const _SoftNavBar({required this.current, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.only(top: 6, bottom: bottomInset + 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: p.shadowDark.withValues(alpha: p.isDark ? 0.9 : 0.6),
            offset: const Offset(0, -6),
            blurRadius: 24,
          ),
        ],
      ),
      child: Row(
        children: [
          for (final (i, t) in _MainShellState._tabs.indexed)
            Expanded(
              child: _NavItem(
                icon: t.icono,
                label: t.etiqueta,
                color: t.seccion.color,
                selected: i == current,
                onTap: () => onSelect(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: 46,
      height: 46,
      transform: selected
          ? (Matrix4.identity()
              ..translateByDouble(0, -8, 0, 1)
              ..rotateZ(-0.12))
          : Matrix4.identity(),
      transformAlignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: selected ? AppColors.primaryGradient : null,
        border: selected
            ? Border.all(color: Colors.white.withValues(alpha: 0.4))
            : null,
        boxShadow: selected ? p.glow : null,
      ),
      child: Icon(icon, size: 24, color: selected ? Colors.white : color),
    );

    return Semantics(
      selected: selected,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile,
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? p.text : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
