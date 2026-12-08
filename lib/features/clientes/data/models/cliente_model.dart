import '../../domain/entities/cliente.dart';

class ClienteModel extends Cliente {
  const ClienteModel({
    required super.id,
    required super.nombre,
    required super.rncCedula,
    super.correo,
    super.telefono,
    super.direccion,
  });

  factory ClienteModel.fromJson(Map<String, dynamic> json) {
    return ClienteModel(
      id: json['id'].toString(),
      nombre: json['nombre'] as String,
      rncCedula: (json['rnc_cedula'] ?? json['rnc'] ?? '').toString(),
      correo: json['correo'] as String?,
      telefono: json['telefono'] as String?,
      direccion: json['direccion'] as String?,
    );
  }
}
