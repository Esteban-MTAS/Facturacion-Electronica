import 'dart:typed_data';

import '../../../../core/network/api_response.dart';
import '../../domain/entities/invoice_record.dart';
import '../../domain/repositories/invoice_history_repository.dart';
import '../datasources/invoice_history_remote_data_source.dart';

class InvoiceHistoryRepositoryImpl implements InvoiceHistoryRepository {
  final InvoiceHistoryRemoteDataSource _remote;

  InvoiceHistoryRepositoryImpl(this._remote);

  @override
  Future<InvoicePage> fetchPage({int page = 1, int perPage = 20}) =>
      guardApi(() => _remote.fetchPage(page: page, perPage: perPage));

  @override
  Future<InvoiceRecord> fetchInvoice(String id) =>
      guardApi(() => _remote.fetchInvoice(id));

  @override
  Future<Uint8List> downloadPdf(String id) =>
      guardApi(() => _remote.downloadPdf(id));

  @override
  Future<InvoiceShareLink> share(String id, {int hours = 24}) =>
      guardApi(() => _remote.share(id, hours: hours));

  @override
  Future<InvoiceAttachment> uploadAttachment(
    String id, {
    required List<int> bytes,
    required String filename,
    required String categoria,
    String? descripcion,
  }) => guardApi(
    () => _remote.uploadAttachment(
      id,
      bytes: bytes,
      filename: filename,
      categoria: categoria,
      descripcion: descripcion,
    ),
  );

  @override
  Future<void> deleteAttachment(String id, String attachmentId) =>
      guardApi(() => _remote.deleteAttachment(id, attachmentId));

  @override
  Future<InvoiceVerification> verify({String? qr, String? ncf}) =>
      guardApi(() => _remote.verify(qr: qr, ncf: ncf));
}
