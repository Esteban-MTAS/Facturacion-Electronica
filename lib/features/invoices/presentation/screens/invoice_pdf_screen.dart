import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/invoice_history_controller.dart';

/// PDF de la factura (`GET /facturas/{id}/pdf`). Las pruebas lo sustituyen.
final invoicePdfProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, id) => ref.read(invoiceHistoryRepositoryProvider).downloadPdf(id),
);

/// Visor de PDF dentro de la app (HIS-002).
class InvoicePdfScreen extends ConsumerWidget {
  final String invoiceId;

  const InvoicePdfScreen({super.key, required this.invoiceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pdf = ref.watch(invoicePdfProvider(invoiceId));

    return Scaffold(
      appBar: AppBar(title: const Text('PDF de la factura')),
      body: pdf.when(
        loading: () => const LoadingView(mensaje: 'Descargando el PDF...'),
        error: (error, _) => ErrorView(
          mensaje: error is ApiException
              ? error.message
              : 'No se pudo descargar el PDF.',
          onReintentar: () => ref.invalidate(invoicePdfProvider(invoiceId)),
        ),
        data: (bytes) => PdfBytesView(bytes: bytes),
      ),
    );
  }
}

/// Muestra un PDF a partir de sus bytes, con zoom.
class PdfBytesView extends StatefulWidget {
  final Uint8List bytes;

  const PdfBytesView({super.key, required this.bytes});

  @override
  State<PdfBytesView> createState() => _PdfBytesViewState();
}

class _PdfBytesViewState extends State<PdfBytesView> {
  late final PdfControllerPinch _controller = PdfControllerPinch(
    document: PdfDocument.openData(widget.bytes),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PdfViewPinch(
      controller: _controller,
      builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) =>
            const LoadingView(mensaje: 'Abriendo el PDF...'),
        pageLoaderBuilder: (_) =>
            const Center(child: CircularProgressIndicator()),
        errorBuilder: (_, _) =>
            const ErrorView(mensaje: 'El archivo no se pudo mostrar.'),
      ),
    );
  }
}
