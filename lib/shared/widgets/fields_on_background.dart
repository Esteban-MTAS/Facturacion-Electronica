import 'package:flutter/material.dart';

/// Los campos del tema se rellenan con el color de fondo de la app: dentro de
/// una tarjeta blanca se distinguen, pero directamente sobre el fondo se
/// vuelven invisibles. Este envoltorio los rellena con el color de superficie.
class FieldsOnBackground extends StatelessWidget {
  final Widget child;

  const FieldsOnBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          fillColor: theme.colorScheme.surface,
        ),
      ),
      child: child,
    );
  }
}
