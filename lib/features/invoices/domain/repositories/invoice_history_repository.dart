import 'dart:typed_data';

import '../entities/invoice_record.dart';

/// Resultado de `GET /facturas/verificar`.
class InvoiceVerification {
  final bool encontrada;
  final bool valida;
  final bool esMia;
  final String mensaje;
  final String? ncf;
  final String? consultaDgiiUrl;

  const InvoiceVerification({
    required this.encontrada,
    required this.valida,
    required this.esMia,
    required this.mensaje,
    this.ncf,
    this.consultaDgiiUrl,
  });
}

/// «Mis facturas» (HIS-001/002/003) y adjuntos (ADJ-001). Auth: token de
/// sesión, salvo la verificación (matrícula o token).
///
/// Todos los métodos lanzan `ApiException` ante errores de red, HTTP o
/// respuestas inválidas.
abstract interface class InvoiceHistoryRepository {
  /// `GET /facturas?pagina=&por_pagina=`.
  Future<InvoicePage> fetchPage({int page = 1, int perPage = 20});

  /// `GET /facturas/{id}`: si estaba `enviado`, la API consulta la DGII.
  Future<InvoiceRecord> fetchInvoice(String id);

  /// `GET /facturas/{id}/pdf` (bytes del PDF).
  Future<Uint8List> downloadPdf(String id);

  /// `POST /facturas/{id}/compartir`.
  Future<InvoiceShareLink> share(String id, {int hours = 24});

  /// `POST /facturas/{id}/adjuntos` (multipart, campo `archivo`).
  Future<InvoiceAttachment> uploadAttachment(
    String id, {
    required List<int> bytes,
    required String filename,
    required String categoria,
    String? descripcion,
  });

  /// `DELETE /facturas/{id}/adjuntos/{adjunto_id}`.
  Future<void> deleteAttachment(String id, String attachmentId);

  /// `GET /facturas/verificar` con el texto del QR o el NCF.
  Future<InvoiceVerification> verify({String? qr, String? ncf});
}
