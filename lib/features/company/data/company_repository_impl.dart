import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_auth_mode.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/json_read.dart';
import '../domain/company.dart';

class CompanyRepositoryImpl implements CompanyRepository {
  final Dio _dio;

  CompanyRepositoryImpl(this._dio);

  /// Lee el objeto `MiEmpresa`.
  static Company fromJson(Map<String, dynamic> json) {
    return Company(
      configurada: JsonRead.boolean(json['configurada']),
      nombre: JsonRead.requiredText(json, 'nombre'),
      nombreComercial: JsonRead.text(json['nombre_comercial']),
      direccion: JsonRead.text(json['direccion']),
      telefono: JsonRead.text(json['telefono']),
      correo: JsonRead.text(json['correo']),
      sitioWeb: JsonRead.text(json['sitio_web']),
      rncImpreso: JsonRead.text(json['rnc_impreso']),
      logoUrl: JsonRead.text(json['logo_url']),
      logoPorDefectoUrl: JsonRead.text(json['logo_por_defecto_url']),
      actualizado: JsonRead.date(json['actualizado']),
    );
  }

  static Company _read(Response<dynamic> response, Map<String, dynamic> data) {
    final empresa = data['empresa'];
    if (empresa is! Map<String, dynamic>) {
      throw ApiResponse.invalid(response.statusCode);
    }
    return ApiResponse.parse(response.statusCode, () => fromJson(empresa));
  }

  @override
  Future<Company> fetch() => guardApi(() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.company,
      options: ApiAuth.options(ApiAuthMode.session),
    );
    return _read(response, ApiResponse.requireOk(response));
  });

  @override
  Future<Company> update(CompanyInput input) => guardApi(() async {
    final response = await _dio.put<dynamic>(
      ApiEndpoints.company,
      data: input.toJson(),
      options: ApiAuth.options(ApiAuthMode.session),
    );
    return _read(response, ApiResponse.requireOk(response));
  });

  @override
  Future<String> uploadLogo({
    required List<int> bytes,
    required String filename,
  }) => guardApi(() async {
    final lower = filename.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    final response = await _dio.post<dynamic>(
      ApiEndpoints.companyLogo,
      data: FormData.fromMap({
        'logo': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: DioMediaType.parse(mime),
        ),
      }),
      options: ApiAuth.options(ApiAuthMode.session),
    );
    final data = ApiResponse.requireOk(response, statuses: const [200, 201]);
    return ApiResponse.parse(
      response.statusCode,
      () => JsonRead.requiredText(data, 'logo_url'),
    );
  });

  @override
  Future<void> deleteLogo() => guardApi(() async {
    final response = await _dio.delete<dynamic>(
      ApiEndpoints.companyLogo,
      options: ApiAuth.options(ApiAuthMode.session),
    );
    ApiResponse.requireOk(response);
  });
}
