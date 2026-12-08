import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_theme.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../shared/media/device_services.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/invoice_history_controller.dart';
import '../../domain/repositories/invoice_history_repository.dart';
import '../../../../shared/widgets/fields_on_background.dart';

/// Verifica una factura con su NCF o el texto de su código QR
/// (`GET /facturas/verificar`). Sirve también para facturas de compañeros.
class InvoiceVerifyScreen extends ConsumerStatefulWidget {
  const InvoiceVerifyScreen({super.key});

  @override
  ConsumerState<InvoiceVerifyScreen> createState() =>
      _InvoiceVerifyScreenState();
}

class _InvoiceVerifyScreenState extends ConsumerState<InvoiceVerifyScreen> {
  final _input = TextEditingController();
  bool _loading = false;
  InvoiceVerification? _result;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      setState(
        () => _error = 'Escribe un NCF (E31…, E32…) o pega el texto del QR.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    final isQr = text.startsWith('http');
    try {
      final result = await ref
          .read(invoiceHistoryRepositoryProvider)
          .verify(
            qr: isQr ? text : null,
            ncf: isQr ? null : text.toUpperCase(),
          );
      if (mounted) setState(() => _result = result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;

    return Scaffold(
      appBar: AppBar(title: const Text('Verificar factura')),
      body: FieldsOnBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Comprueba si una factura electrónica es auténtica: escribe su NCF o pega el enlace de su código QR.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _input,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _verify(),
                decoration: InputDecoration(
                  labelText: 'NCF o enlace del QR',
                  hintText: 'E320000000001',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                texto: 'Verificar',
                cargando: _loading,
                onPressed: _verify,
              ),
              if (result != null) ...[
                const SizedBox(height: 20),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              result.valida
                                  ? Icons.verified_rounded
                                  : Icons.gpp_bad_outlined,
                              size: 32,
                              color: result.valida
                                  ? AppColors.green
                                  : theme.colorScheme.error,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                result.valida
                                    ? 'Factura válida'
                                    : result.encontrada
                                    ? 'Los datos no coinciden'
                                    : 'Factura no encontrada',
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(result.mensaje),
                        if (result.ncf != null) ...[
                          const SizedBox(height: 4),
                          Text('NCF ${result.ncf}'),
                        ],
                        if (result.encontrada)
                          Text(
                            result.esMia
                                ? 'La emitiste tú.'
                                : 'La emitió otro usuario.',
                            style: theme.textTheme.bodySmall,
                          ),
                        if (result.consultaDgiiUrl != null) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => ref
                                .read(urlOpenerProvider)
                                .open(result.consultaDgiiUrl!),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Consultar en la DGII'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
