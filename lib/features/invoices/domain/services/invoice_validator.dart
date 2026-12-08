import '../decimal_amount.dart';
import '../entities/invoice_draft.dart';
import '../entities/invoice_line.dart';
import '../entities/invoice_type.dart';
import 'invoice_calculator.dart';

/// Campo del formulario al que se refiere un problema.
enum InvoiceField { rnc, razonSocial, direccion, lines, notas }

class InvoiceIssue {
  final InvoiceField field;
  final String message;

  const InvoiceIssue(this.field, this.message);

  @override
  bool operator ==(Object other) =>
      other is InvoiceIssue && other.field == field && other.message == message;

  @override
  int get hashCode => Object.hash(field, message);

  @override
  String toString() => message;
}

/// Reglas del formulario (contrato OpenAPI 1.5.0 y respuestas reales de
/// `POST /facturas/calcular`).
abstract final class InvoiceValidator {
  static const rncRequired31 =
      'La factura de crédito fiscal (31) requiere el RNC o la cédula del '
      'cliente.';
  static const rncRequiredLarge32 =
      'Una factura de consumo (32) de RD\$250,000 o más requiere el RNC o la '
      'cédula del cliente.';
  static const rncFormat =
      'El RNC debe tener 9 dígitos y la cédula 11 (sin letras).';
  static const businessNameRequired =
      'La factura de crédito fiscal (31) requiere la razón social del cliente.';
  static const noLines = 'Agrega al menos un producto o servicio.';

  /// Problemas que impiden emitir la factura. Vacío si está completa.
  static List<InvoiceIssue> issues(InvoiceDraft draft) {
    final issues = <InvoiceIssue>[];
    final rnc = draft.normalizedRnc;
    final total = InvoiceCalculator.totals(draft.lines).total;

    if (rnc.isNotEmpty && !draft.hasValidRnc) {
      issues.add(const InvoiceIssue(InvoiceField.rnc, rncFormat));
    } else if (rnc.isEmpty) {
      if (draft.type == InvoiceType.creditoFiscal) {
        issues.add(const InvoiceIssue(InvoiceField.rnc, rncRequired31));
      } else if (total >= InvoiceLimits.consumerReceiverThreshold) {
        issues.add(const InvoiceIssue(InvoiceField.rnc, rncRequiredLarge32));
      }
    }

    if (draft.type == InvoiceType.creditoFiscal &&
        draft.razonSocial.trim().isEmpty) {
      issues.add(
        const InvoiceIssue(InvoiceField.razonSocial, businessNameRequired),
      );
    }

    final razonSocial = lengthError(
      draft.razonSocial,
      InvoiceLimits.businessNameLength,
    );
    if (razonSocial != null) {
      issues.add(InvoiceIssue(InvoiceField.razonSocial, razonSocial));
    }

    final direccion = lengthError(draft.direccion, InvoiceLimits.addressLength);
    if (direccion != null) {
      issues.add(InvoiceIssue(InvoiceField.direccion, direccion));
    }

    final notas = lengthError(draft.notas, InvoiceLimits.notesLength);
    if (notas != null) {
      issues.add(InvoiceIssue(InvoiceField.notas, notas));
    }

    if (draft.lines.isEmpty) {
      issues.add(const InvoiceIssue(InvoiceField.lines, noLines));
    }

    for (final (index, line) in draft.lines.indexed) {
      final error = lineError(line);
      if (error != null) {
        issues.add(
          InvoiceIssue(InvoiceField.lines, 'Línea ${index + 1}: $error'),
        );
      }
    }

    return issues;
  }

  /// Error de una línea ya construida (el editor no deja guardar líneas
  /// inválidas; esto protege los datos que lleguen de otra parte).
  static String? lineError(InvoiceLine line) {
    return description(line.descripcion) ??
        _quantityRange(line.quantity) ??
        _priceRange(line.unitPrice) ??
        (InvoiceLimits.itbisRates.contains(line.itbisRate)
            ? null
            : 'Tasa de ITBIS no válida.') ??
        _discountRange(line.discount, line.grossTenThousandths);
  }

  static String? lengthError(String value, int max) {
    return value.trim().length > max ? 'Máximo $max caracteres.' : null;
  }

  // Validadores de los campos del editor de líneas (texto del usuario).

  static String? description(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return 'Escribe la descripción.';
    return lengthError(text, InvoiceLimits.descriptionLength);
  }

  static String? quantity(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return 'Escribe la cantidad.';
    if (DecimalAmount.hasTooManyDecimals(text)) return 'Máximo 2 decimales.';

    final parsed = DecimalAmount.parse(text);
    if (parsed == null) return 'Cantidad no válida.';
    return _quantityRange(parsed);
  }

  static String? unitPrice(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return 'Escribe el precio.';
    if (DecimalAmount.hasTooManyDecimals(text)) return 'Máximo 2 decimales.';

    final parsed = DecimalAmount.parse(text);
    if (parsed == null) return 'Precio no válido.';
    return _priceRange(parsed);
  }

  /// [quantity] y [unitPrice] son los textos de los otros campos: el
  /// descuento no puede superar su producto.
  static String? discount(
    String? value, {
    required String quantity,
    required String unitPrice,
  }) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return null;
    if (DecimalAmount.hasTooManyDecimals(text)) return 'Máximo 2 decimales.';

    final parsed = DecimalAmount.parse(text);
    if (parsed == null) return 'Descuento no válido.';

    final q = DecimalAmount.parse(quantity);
    final p = DecimalAmount.parse(unitPrice);
    if (q == null || p == null) return null;

    return _discountRange(parsed, q * p);
  }

  static String? _quantityRange(int quantity) {
    if (quantity <= 0) return 'La cantidad debe ser mayor que 0.';
    if (quantity > InvoiceLimits.maxQuantity) {
      return 'La cantidad máxima es '
          '${DecimalAmount.quantity(InvoiceLimits.maxQuantity)}.';
    }
    return null;
  }

  static String? _priceRange(int price) {
    if (price < 0) return 'El precio no puede ser negativo.';
    if (price > InvoiceLimits.maxUnitPrice) {
      return 'El precio máximo es '
          '${DecimalAmount.money(InvoiceLimits.maxUnitPrice)}.';
    }
    return null;
  }

  static String? _discountRange(int discount, int grossTenThousandths) {
    if (discount < 0) return 'El descuento no puede ser negativo.';
    if (discount * 100 > grossTenThousandths) {
      return 'El descuento supera el monto de la línea.';
    }
    return null;
  }
}
