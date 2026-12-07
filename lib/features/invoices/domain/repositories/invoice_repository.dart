import '../entities/invoice_catalogs.dart';
import '../entities/invoice_draft.dart';
import '../entities/invoice_totals.dart';

abstract interface class InvoiceRepository {
  /// Listas del formulario (`GET /catalogos`, auth: matrícula o token).
  ///
  /// Lanza `ApiException` ante errores de red, HTTP o respuestas inválidas.
  Future<InvoiceCatalogs> fetchCatalogs();

  /// Totales calculados por la API sin emitir (`POST /facturas/calcular`,
  /// auth: matrícula o token). No llega a la DGII ni consume NCF.
  ///
  /// Lanza `ApiException` ante errores de red, HTTP o respuestas inválidas.
  Future<InvoiceCalculation> calculate(InvoiceDraft draft);
}
