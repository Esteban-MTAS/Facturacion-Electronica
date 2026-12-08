/// Datos de un contribuyente consultado en línea en la DGII (`GET /rnc/{rnc}`).
class Contribuyente {
  final String rnc;
  final String nombre;
  final String? nombreComercial;
  final String? estado;
  final String? actividadEconomica;

  const Contribuyente({
    required this.rnc,
    required this.nombre,
    this.nombreComercial,
    this.estado,
    this.actividadEconomica,
  });
}
