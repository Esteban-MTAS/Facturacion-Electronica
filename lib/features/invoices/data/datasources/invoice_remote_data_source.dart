import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../../../location/domain/entities/geo_location.dart';
import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_draft.dart';
import '../../domain/entities/invoice_totals.dart';
import '../../domain/entities/issued_invoice.dart';
import '../models/invoice_calculation_model.dart';
import '../models/invoice_catalogs_model.dart';
import '../models/invoice_request.dart';
import '../models/issued_invoice_model.dart';

class InvoiceRemoteDataSource {
  final Dio _dio;

  InvoiceRemoteDataSource(this._dio);

  /// `GET /catalogos` (auth: matrícula o token).
  Future<InvoiceCatalogs> fetchCatalogs() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.catalogs,
      options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
    );

    return _parse(response, InvoiceCatalogsModel.fromResponse);
  }

  /// `POST /facturas/calcular` (auth: matrícula o token).
  Future<InvoiceCalculation> calculate(InvoiceDraft draft) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.calculateInvoice,
      data: InvoiceRequest.calculation(draft),
      options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
    );

    return _parse(response, InvoiceCalculationModel.fromResponse);
  }

  /// `POST /facturas` (auth: token de sesión). La API responde 201 al
  /// emitir; se acepta 200 por si devuelve la factura ya emitida con el
  /// mismo `uid`.
  Future<IssuedInvoice> issue(
    InvoiceDraft draft, {
    required GeoLocation location,
    required String uid,
  }) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.invoices,
      data: InvoiceRequest.issueBody(draft, location: location, uid: uid),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    return _parse(
      response,
      IssuedInvoiceModel.fromResponse,
      expectedStatuses: const [200, 201],
    );
  }

  /// `GET /facturas/{id}/estado` (auth: token de sesión).
  Future<InvoiceStatusCheck> checkStatus(String id) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.invoiceStatus(id),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    return _parse(response, IssuedInvoiceModel.statusFromResponse);
  }

  T _parse<T>(
    Response<dynamic> response,
    T Function(dynamic) read, {
    List<int> expectedStatuses = const [200],
  }) {
    if (!expectedStatuses.contains(response.statusCode)) {
      throw _invalidResponse(response.statusCode);
    }

    try {
      return read(response.data);
    } on FormatException {
      throw _invalidResponse(response.statusCode);
    }
  }

  ApiException _invalidResponse(int? statusCode) {
    return ApiException(
      message: 'La respuesta del servidor no es válida.',
      code: 'INVALID_RESPONSE',
      statusCode: statusCode,
    );
  }
}
