import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_line.dart';
import '../../domain/entities/invoice_type.dart';

/// Lectura de `GET /catalogos` (`{ok, catalogos: {nombre: [{codigo, nombre}]}}`).
///
/// Solo se leen las listas del formulario. Los códigos llegan como texto o
/// como número según el catálogo (las provincias mezclan ambos), así que se
/// aceptan los dos.
abstract final class InvoiceCatalogsModel {
  static InvoiceCatalogs fromResponse(dynamic data) {
    if (data is! Map || data['catalogos'] is! Map) {
      throw const FormatException('Falta «catalogos».');
    }

    final catalogos = data['catalogos'] as Map;

    final types = [
      for (final entry in _entries(catalogos, 'tipos_ecf'))
        if (InvoiceType.fromCode(entry.code) case final type?)
          InvoiceTypeInfo(type, entry.name, entry.usage),
    ];

    final catalogs = InvoiceCatalogs(
      types: List.unmodifiable(types),
      tiposPago: _options(catalogos, 'tipos_pago'),
      formasPago: _options(catalogos, 'formas_pago'),
      tasasItbis: _options(
        catalogos,
        'tasas_itbis',
        allowed: InvoiceLimits.itbisRates,
      ),
      bienServicio: _options(
        catalogos,
        'bien_servicio',
        allowed: [for (final kind in ItemKind.values) kind.code],
      ),
    );

    if (catalogs.types.length != InvoiceType.values.length ||
        catalogs.tiposPago.isEmpty ||
        catalogs.formasPago.isEmpty ||
        catalogs.tasasItbis.isEmpty ||
        catalogs.bienServicio.isEmpty) {
      throw const FormatException('Catálogos incompletos.');
    }

    return catalogs;
  }

  static List<CatalogOption> _options(
    Map catalogos,
    String name, {
    List<int>? allowed,
  }) {
    return List.unmodifiable([
      for (final entry in _entries(catalogos, name))
        if (int.tryParse(entry.code) case final code?)
          if (allowed == null || allowed.contains(code))
            CatalogOption(code, entry.name),
    ]);
  }

  static Iterable<({String code, String name, String usage})> _entries(
    Map catalogos,
    String name,
  ) sync* {
    final list = catalogos[name];
    if (list is! List) throw FormatException('Falta el catálogo «$name».');

    for (final item in list) {
      if (item is! Map) continue;

      final code = item['codigo']?.toString().trim() ?? '';
      final label = item['nombre']?.toString().trim() ?? '';

      if (code.isEmpty || label.isEmpty) continue;

      yield (code: code, name: label, usage: item['uso']?.toString() ?? '');
    }
  }
}
