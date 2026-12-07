import 'package:flutter/material.dart';

import '../widgets/location_status_card.dart';

/// Comprobación del permiso y del GPS (FAC-002).
///
/// PROVISIONAL hasta FAC-001: la tarjeta de ubicación se integrará en el
/// formulario de la factura. Mientras tanto, esta pantalla permite validar el
/// permiso y la lectura real en el teléfono.
class LocationCheckScreen extends StatelessWidget {
  const LocationCheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ubicación GPS')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Cada factura se emite con la ubicación real del teléfono. '
                    'Sin ella no se puede emitir. Aquí puedes comprobar que el '
                    'permiso y el GPS funcionan.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  const LocationStatusCard(requestOnStart: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
