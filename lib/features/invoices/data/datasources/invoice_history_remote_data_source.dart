import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../../../../core/network/api_response.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/invoice_record.dart';
import '../../domain/repositories/invoice_history_repository.dart';
import '../models/invoice_record_model.dart';

class InvoiceHistoryRemoteDataSource {
  final Dio _dio;

  InvoiceHistoryRemoteDataSource(this._dio);

  Future<InvoicePage> fetchPage({
    required int page,
    required int perPage,
  }) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.invoices,
      queryParameters: {'pagina': page, 'por_pagina': perPage},
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response);
    final list = data['facturas'];
    if (list is! List) throw ApiResponse.invalid(response.statusCode);

    return ApiResponse.parse(response.statusCode, () {
      final facturas = list
          .whereType<Map<String, dynamic>>()
          .map(InvoiceRecordModel.fromJson)
          .toList();
      return InvoicePage(
        facturas: facturas,
        total: JsonRead.integer(data['total'], fallback: facturas.length),
        pagina: JsonRead.integer(data['pagina'], fallback: page),
      );
    });
  }

  Future<InvoiceRecord> fetchInvoice(String id) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.invoice(id),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response);
    final factura = data['factura'];
    if (factura is! Map<String, dynamic>) {
      throw ApiResponse.invalid(response.statusCode);
    }
    return ApiResponse.parse(
      response.statusCode,
      () => InvoiceRecordModel.fromJson(factura),
    );
  }

  Future<Uint8List> downloadPdf(String id) async {
    final response = await _dio.get<List<int>>(
      ApiEndpoints.invoicePdf(id),
      options: ApiAuth.options(
        ApiAuthMode.session,
        responseType: ResponseType.bytes,
      ),
    );

    final bytes = response.data;
    // Un PDF empieza con «%PDF».
    if (response.statusCode != 200 ||
        bytes == null ||
        bytes.length < 4 ||
        String.fromCharCodes(bytes.take(4)) != '%PDF') {
      throw ApiResponse.invalid(response.statusCode);
    }
    return Uint8List.fromList(bytes);
  }

  Future<InvoiceShareLink> share(String id, {required int hours}) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.shareInvoice(id),
      data: {'horas': hours},
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response, statuses: const [200, 201]);
    return ApiResponse.parse(
      response.statusCode,
      () => InvoiceShareLink(
        url: JsonRead.requiredText(data, 'url'),
        whatsappUrl: JsonRead.text(data['whatsapp_url']),
        mailtoUrl: JsonRead.text(data['mailto_url']),
        expira: JsonRead.date(data['expira']),
      ),
    );
  }

  Future<InvoiceAttachment> uploadAttachment(
    String id, {
    required List<int> bytes,
    required String filename,
    required String categoria,
    String? descripcion,
  }) async {
    final lower = filename.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';

    final form = FormData.fromMap({
      'archivo': MultipartFile.fromBytes(
        bytes,
        filename: filename,
        contentType: DioMediaType.parse(mime),
      ),
      'categoria': categoria,
      if (descripcion != null && descripcion.trim().isNotEmpty)
        'descripcion': descripcion.trim(),
    });

    final response = await _dio.post<dynamic>(
      ApiEndpoints.invoiceAttachments(id),
      data: form,
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response, statuses: const [200, 201]);
    final adjunto = data['adjunto'];
    final parsed = adjunto is Map<String, dynamic>
        ? InvoiceRecordModel.attachmentFromJson(adjunto)
        : null;
    if (parsed == null) throw ApiResponse.invalid(response.statusCode);
    return parsed;
  }

  Future<void> deleteAttachment(String id, String attachmentId) async {
    final response = await _dio.delete<dynamic>(
      ApiEndpoints.invoiceAttachment(id, attachmentId),
      options: ApiAuth.options(ApiAuthMode.session),
    );
    ApiResponse.requireOk(response);
  }

  Future<InvoiceVerification> verify({String? qr, String? ncf}) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.verifyInvoice,
      queryParameters: {
        if (qr != null && qr.trim().isNotEmpty) 'qr': qr.trim(),
        if (ncf != null && ncf.trim().isNotEmpty) 'ncf': ncf.trim(),
      },
      options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
    );

    final data = ApiResponse.requireOk(response);
    final encontrada = JsonRead.boolean(data['encontrada']);
    final valida = JsonRead.boolean(data['valida']);
    return InvoiceVerification(
      encontrada: encontrada,
      valida: valida,
      esMia: JsonRead.boolean(data['es_mia']),
      ncf: JsonRead.text(data['ncf']),
      consultaDgiiUrl: JsonRead.text(data['consulta_dgii_url']),
      mensaje:
          JsonRead.text(data['mensaje']) ??
          (valida
              ? 'La factura es válida.'
              : encontrada
              ? 'Los datos no coinciden con la factura emitida.'
              : 'No se encontró la factura.'),
    );
  }
}
