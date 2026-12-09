import '../../../location/domain/entities/geo_location.dart';
import '../entities/invoice_catalogs.dart';
import '../entities/invoice_draft.dart';
import '../entities/invoice_totals.dart';
import '../entities/issued_invoice.dart';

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

  /// Emite la factura (`POST /facturas`, auth: token de sesión). Firma el
  /// e-CF, lo envía a la DGII TesteCF y **consume un NCF**.
  ///
  /// [uid] evita duplicados: repetir la misma factura con el mismo [uid]
  /// devuelve la ya emitida en lugar de crear otra.
  ///
  /// Lanza `ApiException` ante errores de red, HTTP o respuestas inválidas.
  Future<IssuedInvoice> issue(
    InvoiceDraft draft, {
    required GeoLocation location,
    required String uid,
  });

  /// Consulta el estado en la DGII (`GET /facturas/{id}/estado`, auth:
  /// token de sesión).
  ///
  /// Lanza `ApiException` ante errores de red, HTTP o respuestas inválidas.
  Future<InvoiceStatusCheck> checkStatus(String id);
}
