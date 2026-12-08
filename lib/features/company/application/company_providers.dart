import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../shared/media/device_services.dart';
import '../data/company_repository_impl.dart';
import '../domain/company.dart';

final companyRepositoryProvider = Provider<CompanyRepository>((ref) {
  return CompanyRepositoryImpl(ref.watch(apiClientProvider));
});

class CompanyState {
  final Company? company;
  final bool loading;
  final ApiException? failure;
  final bool saving;
  final bool logoBusy;

  const CompanyState({
    this.company,
    this.loading = false,
    this.failure,
    this.saving = false,
    this.logoBusy = false,
  });

  CompanyState copyWith({
    Company? company,
    bool? loading,
    ApiException? failure,
    bool clearFailure = false,
    bool? saving,
    bool? logoBusy,
  }) {
    return CompanyState(
      company: company ?? this.company,
      loading: loading ?? this.loading,
      failure: clearFailure ? null : failure ?? this.failure,
      saving: saving ?? this.saving,
      logoBusy: logoBusy ?? this.logoBusy,
    );
  }
}

/// «Mi empresa» (EXT-001): datos y logo que salen en los PDF.
///
/// [save], [uploadLogo] y [deleteLogo] relanzan la `ApiException` para que
/// la pantalla muestre el mensaje de la API.
final companyControllerProvider =
    NotifierProvider.autoDispose<CompanyController, CompanyState>(
      CompanyController.new,
    );

class CompanyController extends Notifier<CompanyState> {
  @override
  CompanyState build() {
    Future.microtask(() {
      if (ref.mounted) refresh();
    });
    return const CompanyState(loading: true);
  }

  CompanyRepository get _repository => ref.read(companyRepositoryProvider);

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearFailure: true);
    try {
      final company = await _repository.fetch();
      if (!ref.mounted) return;
      state = state.copyWith(company: company, loading: false);
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, failure: e);
    }
  }

  Future<void> save(CompanyInput input) async {
    if (state.saving) return;
    state = state.copyWith(saving: true);
    try {
      final company = await _repository.update(input);
      if (!ref.mounted) return;
      state = state.copyWith(company: company, saving: false);
    } on ApiException {
      if (ref.mounted) state = state.copyWith(saving: false);
      rethrow;
    }
  }

  /// Sube [image] como logo y vuelve a leer la empresa.
  Future<void> uploadLogo(PickedImage image) async {
    if (image.bytes.length > CompanyLimits.logoMaxBytes) {
      throw const ApiException(
        message: 'El logo supera 6 MB. Elige una imagen más pequeña.',
        code: 'LOGO_TOO_LARGE',
      );
    }
    await _withLogo(
      () =>
          _repository.uploadLogo(bytes: image.bytes, filename: image.filename),
    );
  }

  Future<void> deleteLogo() => _withLogo(_repository.deleteLogo);

  Future<void> _withLogo(Future<Object?> Function() action) async {
    if (state.logoBusy) return;
    state = state.copyWith(logoBusy: true);
    try {
      await action();
      final company = await _repository.fetch();
      if (!ref.mounted) return;
      state = state.copyWith(company: company, logoBusy: false);
    } on ApiException {
      if (ref.mounted) state = state.copyWith(logoBusy: false);
      rethrow;
    }
  }
}
