import '../../domain/entities/contribuyente.dart';

class ContribuyenteModel extends Contribuyente {
  const ContribuyenteModel({
    required super.rnc,
    required super.nombre,
    super.nombreComercial,
    super.estado,
    super.actividadEconomica,
  });

  /// Lanza [FormatException] si falta el nombre; el datasource la convierte
  /// en `INVALID_RESPONSE`.
  factory ContribuyenteModel.fromJson(Map<String, dynamic> json) {
    final nombre = json['nombre'];
    if (nombre is! String || nombre.trim().isEmpty) {
      throw const FormatException('Contribuyente sin nombre.');
    }
    return ContribuyenteModel(
      rnc: (json['rnc'] ?? '').toString(),
      nombre: nombre.trim(),
      nombreComercial: _opcional(json['nombre_comercial']),
      estado: _opcional(json['estado']),
      actividadEconomica: _opcional(json['actividad_economica']),
    );
  }

  static String? _opcional(Object? value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}
