class ClienteRequest {
  final String nombre;
  final String rncCedula;
  final String? correo;
  final String? telefono;
  final String? direccion;

  const ClienteRequest({
    required this.nombre,
    required this.rncCedula,
    this.correo,
    this.telefono,
    this.direccion,
  });

  Map<String, dynamic> toJson() {
    return {
      'nombre': nombre.trim(),
      'rnc_cedula': rncCedula.trim(),
      if (correo != null && correo!.isNotEmpty) 'correo': correo!.trim(),
      if (telefono != null && telefono!.isNotEmpty)
        'telefono': telefono!.trim(),
      if (direccion != null && direccion!.isNotEmpty)
        'direccion': direccion!.trim(),
    };
  }
}
