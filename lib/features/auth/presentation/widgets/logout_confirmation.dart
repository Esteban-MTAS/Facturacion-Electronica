import 'package:flutter/material.dart';

/// Pide confirmación antes de cerrar la sesión en el dispositivo.
Future<bool> confirmLogout(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Cerrar sesión'),
      content: const Text(
        '¿Deseas cerrar la sesión en este dispositivo? '
        'Tendrás que volver a iniciar sesión para continuar.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );

  return confirmed ?? false;
}
