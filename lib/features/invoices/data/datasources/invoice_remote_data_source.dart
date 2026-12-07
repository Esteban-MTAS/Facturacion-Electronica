import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_draft.dart';
import '../../domain/entities/invoice_totals.dart';
import '../models/invoice_calculation_model.dart';
import '../models/invoice_catalogs_model.dart';
import '../models/invoice_request.dart';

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

  T _parse<T>(Response<dynamic> response, T Function(dynamic) read) {
    if (response.statusCode != 200) {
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
