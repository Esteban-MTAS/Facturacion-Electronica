import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_auth_mode.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/json_read.dart';
import '../../invoices/domain/decimal_amount.dart';
import '../domain/exchange_rates.dart';

class ExchangeRatesRepositoryImpl implements ExchangeRatesRepository {
  final Dio _dio;

  ExchangeRatesRepositoryImpl(this._dio);

  /// Lee la respuesta de `GET /tasas` (OpenAPI 1.5.0).
  static ExchangeRates fromJson(Map<String, dynamic> data) {
    final list = data['tasas'];
    if (list is! List) throw const FormatException('Sin tasas.');
    final tasas = <ExchangeRate>[];
    for (final item in list.whereType<Map<String, dynamic>>()) {
      final valor = JsonRead.decimal(item['dop_por_unidad']);
      if (valor == null || valor <= 0) continue;
      final moneda = JsonRead.requiredText(item, 'moneda').toUpperCase();
      tasas.add(
        ExchangeRate(
          moneda: moneda,
          nombre: JsonRead.text(item['nombre']) ?? moneda,
          dopPorUnidad: valor,
        ),
      );
    }

    CurrencyConversion? conversion;
    final raw = data['conversion'];
    if (raw is Map<String, dynamic>) {
      final resultado = JsonRead.decimal(raw['resultado']);
      if (resultado == null) throw const FormatException('Sin resultado.');
      conversion = CurrencyConversion(
        monto: JsonRead.decimal(raw['monto']) ?? 0,
        de: JsonRead.requiredText(raw, 'de').toUpperCase(),
        a: JsonRead.requiredText(raw, 'a').toUpperCase(),
        resultado: resultado,
        tasa: JsonRead.decimal(raw['tasa']) ?? 0,
      );
    }

    return ExchangeRates(
      base: (JsonRead.text(data['base']) ?? 'DOP').toUpperCase(),
      actualizado: JsonRead.date(data['actualizado']),
      fuente: JsonRead.text(data['fuente']),
      tasas: tasas,
      conversion: conversion,
    );
  }

  Future<ExchangeRates> _get(Map<String, dynamic>? query) => guardApi(() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.exchangeRates,
      queryParameters: query,
      options: ApiAuth.options(ApiAuthMode.session),
    );
    final data = ApiResponse.requireOk(response);
    return ApiResponse.parse(response.statusCode, () => fromJson(data));
  });

  @override
  Future<ExchangeRates> fetchRates() => _get(null);

  @override
  Future<ExchangeRates> convert({
    required int montoCentesimas,
    required String de,
    required String a,
  }) =>
      _get({'monto': DecimalAmount.toInput(montoCentesimas), 'de': de, 'a': a});
}
