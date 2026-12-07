import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';
import '../data/datasources/invoice_remote_data_source.dart';
import '../data/repositories/invoice_repository_impl.dart';
import '../domain/entities/invoice_catalogs.dart';
import '../domain/repositories/invoice_repository.dart';

final invoiceRemoteDataSourceProvider = Provider<InvoiceRemoteDataSource>((
  ref,
) {
  return InvoiceRemoteDataSource(ref.watch(apiClientProvider));
});

final invoiceRepositoryProvider = Provider<InvoiceRepository>((ref) {
  return InvoiceRepositoryImpl(ref.watch(invoiceRemoteDataSourceProvider));
});

/// Espera tras el último cambio antes de pedir el cálculo a la API, para no
/// enviar una solicitud por cada tecla. Las pruebas la reducen.
final invoiceCalculationDelayProvider = Provider<Duration>((ref) {
  return const Duration(milliseconds: 800);
});

/// Estado de los catálogos del formulario.
class InvoiceCatalogsState {
  final InvoiceCatalogs? catalogs;
  final bool loading;
  final ApiException? failure;

  const InvoiceCatalogsState({
    this.catalogs,
    this.loading = false,
    this.failure,
  });
}

/// Catálogos de `GET /catalogos`.
///
/// Se cargan una vez y se conservan mientras la aplicación está abierta:
/// abrir otra factura no repite la solicitud. [load] comparte la solicitud en
/// curso y no hay reintentos automáticos.
final invoiceCatalogsProvider =
    NotifierProvider<InvoiceCatalogsController, InvoiceCatalogsState>(
      InvoiceCatalogsController.new,
    );

class InvoiceCatalogsController extends Notifier<InvoiceCatalogsState> {
  Future<void>? _inFlight;

  @override
  InvoiceCatalogsState build() {
    // Riverpod no permite modificar el estado durante la construcción.
    Future.microtask(() {
      if (ref.mounted) load();
    });

    return const InvoiceCatalogsState(loading: true);
  }

  /// Carga los catálogos (también sirve para reintentar).
  Future<void> load() {
    if (state.catalogs != null) return Future.value();

    return _inFlight ??= _fetch().whenComplete(() => _inFlight = null);
  }

  Future<void> _fetch() async {
    state = const InvoiceCatalogsState(loading: true);

    ApiException failure;

    try {
      final catalogs = await ref
          .read(invoiceRepositoryProvider)
          .fetchCatalogs();

      if (!ref.mounted) return;

      state = InvoiceCatalogsState(catalogs: catalogs);
      return;
    } on ApiException catch (error) {
      failure = error;
    } catch (_) {
      failure = const ApiException(
        message: 'No se pudieron cargar las listas del formulario.',
        code: 'UNKNOWN',
      );
    }

    if (!ref.mounted) return;

    state = InvoiceCatalogsState(failure: failure);
  }
}
