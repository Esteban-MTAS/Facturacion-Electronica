import 'package:flutter/material.dart';

import '../../../../app/app_theme.dart';
import '../../domain/entities/issued_invoice.dart';

/// Color e icono de cada estado DGII.
(IconData, Color) dgiiStatusStyle(DgiiStatus estado, ColorScheme scheme) {
  return switch (estado) {
    DgiiStatus.aceptado => (Icons.check_circle_rounded, AppColors.green),
    DgiiStatus.aceptadoConObservaciones => (
      Icons.check_circle_outline_rounded,
      const Color(0xFF8A6D00),
    ),
    DgiiStatus.rechazado => (Icons.cancel_rounded, scheme.error),
    DgiiStatus.enviado => (Icons.schedule_rounded, scheme.primary),
    DgiiStatus.desconocido => (Icons.help_outline_rounded, scheme.outline),
  };
}

/// Etiqueta compacta del estado DGII para listas.
class DgiiStatusBadge extends StatelessWidget {
  final DgiiStatus estado;

  const DgiiStatusBadge({super.key, required this.estado});

  String get _short => switch (estado) {
    DgiiStatus.aceptado => 'Aceptada',
    DgiiStatus.aceptadoConObservaciones => 'Con observaciones',
    DgiiStatus.rechazado => 'Rechazada',
    DgiiStatus.enviado => 'En proceso',
    DgiiStatus.desconocido => 'Sin estado',
  };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = dgiiStatusStyle(
      estado,
      Theme.of(context).colorScheme,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            _short,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
