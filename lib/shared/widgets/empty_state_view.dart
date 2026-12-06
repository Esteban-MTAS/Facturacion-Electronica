import 'package:flutter/material.dart';

class EmptyStateView extends StatelessWidget {
  final String mensaje;
  final IconData icono;
  final String? textoAccion;
  final VoidCallback? onAccion;
  const EmptyStateView({
    super.key,
    required this.mensaje,
    this.icono = Icons.inbox_outlined,
    this.textoAccion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (textoAccion != null && onAccion != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAccion, child: Text(textoAccion!)),
            ],
          ],
        ),
      ),
    );
  }
}
