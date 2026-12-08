import 'package:dio/dio.dart';

import '../../../../core/errors/api_error_handler.dart';
import '../../../../core/errors/api_exception.dart';
import '../../domain/entities/invoice_catalogs.dart';
import '../../domain/entities/invoice_draft.dart';
import '../../domain/entities/invoice_totals.dart';
import '../../domain/repositories/invoice_repository.dart';
import '../datasources/invoice_remote_data_source.dart';

class InvoiceRepositoryImpl implements InvoiceRepository {
  final InvoiceRemoteDataSource _remoteDataSource;

  InvoiceRepositoryImpl(this._remoteDataSource);

  @override
  Future<InvoiceCatalogs> fetchCatalogs() {
    return _guard(_remoteDataSource.fetchCatalogs);
  }

  @override
  Future<InvoiceCalculation> calculate(InvoiceDraft draft) {
    return _guard(() => _remoteDataSource.calculate(draft));
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      final failure = error.error;

      throw failure is ApiException ? failure : ApiErrorHandler.handle(error);
    }
  }
}
