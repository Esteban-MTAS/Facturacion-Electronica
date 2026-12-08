/// Punto de una serie (`por_dia`, `por_mes` o `por_tipo`). Montos en
/// centavos.
class StatsPoint {
  final String label;
  final int cantidad;
  final int total;
  final int itbis;

  const StatsPoint({
    required this.label,
    required this.cantidad,
    required this.total,
    this.itbis = 0,
  });
}

/// Cliente o producto del top 5.
class StatsRank {
  final String nombre;
  final int cantidad;
  final int total;

  const StatsRank({
    required this.nombre,
    required this.cantidad,
    required this.total,
  });
}

/// Respuesta de `GET /estadisticas` (excluye las facturas rechazadas).
class DashboardStats {
  final int facturas;
  final int total;
  final int itbis;
  final int promedio;
  final int facturaMayor;
  final int clientes;
  final int productos;
  final Map<String, int> porEstado;
  final List<StatsPoint> porTipo;
  final List<StatsPoint> porDia;
  final List<StatsPoint> porMes;
  final List<StatsRank> topClientes;
  final List<StatsRank> topProductos;

  const DashboardStats({
    this.facturas = 0,
    this.total = 0,
    this.itbis = 0,
    this.promedio = 0,
    this.facturaMayor = 0,
    this.clientes = 0,
    this.productos = 0,
    this.porEstado = const {},
    this.porTipo = const [],
    this.porDia = const [],
    this.porMes = const [],
    this.topClientes = const [],
    this.topProductos = const [],
  });
}

abstract interface class DashboardRepository {
  /// `GET /estadisticas` (auth: token de sesión). Lanza `ApiException`.
  Future<DashboardStats> fetchStats();
}
