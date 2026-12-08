class Cliente {
  final String id;
  final String nombre;
  final String rncCedula;
  final String? correo;
  final String? telefono;
  final String? direccion;

  const Cliente({
    required this.id,
    required this.nombre,
    required this.rncCedula,
    this.correo,
    this.telefono,
    this.direccion,
  });
}
