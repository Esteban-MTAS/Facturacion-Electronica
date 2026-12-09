import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_auth_mode.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/json_read.dart';
import '../domain/dashboard_stats.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final Dio _dio;

  DashboardRepositoryImpl(this._dio);

  @override
  Future<DashboardStats> fetchStats() => guardApi(() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.statistics,
      options: ApiAuth.options(ApiAuthMode.session),
    );
    final data = ApiResponse.requireOk(response);
    return ApiResponse.parse(response.statusCode, () => parse(data));
  });

  /// Lectura de la respuesta de `/estadisticas`.
  static DashboardStats parse(Map<String, dynamic> data) {
    final resumen = data['resumen'];
    if (resumen is! Map) throw const FormatException('Falta «resumen».');

    List<StatsPoint> series(Object? value, String labelKey) => [
      for (final p in JsonRead.objects(value))
        StatsPoint(
          label: JsonRead.text(p[labelKey]) ?? '',
          cantidad: JsonRead.integer(p['cantidad']),
          total: JsonRead.cents(p['total']),
          itbis: JsonRead.cents(p['itbis']),
        ),
    ];

    List<StatsRank> ranks(Object? value, String nameKey, String countKey) => [
      for (final p in JsonRead.objects(value))
        StatsRank(
          nombre:
              JsonRead.text(p[nameKey]) ??
              JsonRead.text(p['rnc']) ??
              'Sin nombre',
          cantidad: JsonRead.integer(p[countKey]),
          total: JsonRead.cents(p['total']),
        ),
    ];

    final estados = data['por_estado'];

    return DashboardStats(
      facturas: JsonRead.integer(resumen['facturas']),
      total: JsonRead.cents(resumen['total']),
      itbis: JsonRead.cents(resumen['itbis']),
      promedio: JsonRead.cents(resumen['promedio']),
      facturaMayor: JsonRead.cents(resumen['factura_mayor']),
      clientes: JsonRead.integer(resumen['clientes']),
      productos: JsonRead.integer(resumen['productos']),
      porEstado: {
        if (estados is Map)
          for (final e in estados.entries)
            e.key.toString(): JsonRead.integer(e.value),
      },
      porTipo: [
        for (final p in JsonRead.objects(data['por_tipo']))
          StatsPoint(
            label:
                '${JsonRead.text(p['tipo_ecf']) ?? ''} ${JsonRead.text(p['nombre']) ?? ''}'
                    .trim(),
            cantidad: JsonRead.integer(p['cantidad']),
            total: JsonRead.cents(p['total']),
            itbis: JsonRead.cents(p['itbis']),
          ),
      ],
      porDia: series(data['por_dia'], 'periodo'),
      porMes: series(data['por_mes'], 'periodo'),
      topClientes: ranks(data['top_clientes'], 'nombre', 'cantidad'),
      topProductos: ranks(data['top_productos'], 'descripcion', 'veces'),
    );
  }
}
