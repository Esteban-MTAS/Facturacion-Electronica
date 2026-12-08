/// Datos de «Mi empresa» que la API imprime en el encabezado de los PDF
/// (`MiEmpresa`, OpenAPI 1.5.0; EXT-001).
class Company {
  /// `false`: los PDF muestran el nombre y el correo del usuario.
  final bool configurada;
  final String nombre;
  final String? nombreComercial;
  final String? direccion;
  final String? telefono;
  final String? correo;
  final String? sitioWeb;

  /// RNC de la empresa de pruebas: lo fija la API y coincide con el XML
  /// firmado y el QR. No se edita.
  final String? rncImpreso;

  /// Logo propio; `null` si se usa el de por defecto.
  final String? logoUrl;
  final String? logoPorDefectoUrl;
  final DateTime? actualizado;

  const Company({
    required this.configurada,
    required this.nombre,
    this.nombreComercial,
    this.direccion,
    this.telefono,
    this.correo,
    this.sitioWeb,
    this.rncImpreso,
    this.logoUrl,
    this.logoPorDefectoUrl,
    this.actualizado,
  });

  /// Logo que sale en los PDF.
  String? get logoVisible => logoUrl ?? logoPorDefectoUrl;
}

/// Cambios de «Mi empresa» (`MiEmpresaCambios`). Se envían todos los campos
/// del formulario: uno vacío borra el dato en la API.
class CompanyInput {
  final String nombre;
  final String nombreComercial;
  final String direccion;
  final String telefono;
  final String correo;
  final String sitioWeb;

  const CompanyInput({
    required this.nombre,
    this.nombreComercial = '',
    this.direccion = '',
    this.telefono = '',
    this.correo = '',
    this.sitioWeb = '',
  });

  Map<String, dynamic> toJson() => {
    'nombre': nombre.trim(),
    'nombre_comercial': nombreComercial.trim(),
    'direccion': direccion.trim(),
    'telefono': telefono.trim(),
    'correo': correo.trim(),
    'sitio_web': sitioWeb.trim(),
  };
}

/// Límites del contrato.
abstract final class CompanyLimits {
  static const nameMin = 2;
  static const nameMax = 120;
  static const tradeNameMax = 120;
  static const addressMax = 250;
  static const phoneMax = 20;

  /// Tamaño máximo del logo que acepta la API.
  static const logoMaxBytes = 6 * 1024 * 1024;
}

/// `/empresa` y `/empresa/logo`. Auth: token de sesión. Lanza
/// `ApiException`.
abstract interface class CompanyRepository {
  /// `GET /empresa`.
  Future<Company> fetch();

  /// `PUT /empresa`.
  Future<Company> update(CompanyInput input);

  /// `POST /empresa/logo` (multipart, campo `logo`). Devuelve `logo_url`.
  Future<String> uploadLogo({
    required List<int> bytes,
    required String filename,
  });

  /// `DELETE /empresa/logo`: vuelve el logo por defecto.
  Future<void> deleteLogo();
}
