import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';
import '../../invoices/domain/decimal_amount.dart';
import '../data/exchange_rates_repository_impl.dart';
import '../domain/exchange_rates.dart';

final exchangeRatesRepositoryProvider = Provider<ExchangeRatesRepository>((
  ref,
) {
  return ExchangeRatesRepositoryImpl(ref.watch(apiClientProvider));
});

class RatesState {
  final ExchangeRates? rates;
  final bool loading;
  final ApiException? failure;
  final CurrencyConversion? conversion;
  final bool converting;

  /// Error de la última conversión (monto no válido o fallo de la API).
  final String? conversionError;

  const RatesState({
    this.rates,
    this.loading = false,
    this.failure,
    this.conversion,
    this.converting = false,
    this.conversionError,
  });

  RatesState copyWith({
    ExchangeRates? rates,
    bool? loading,
    ApiException? failure,
    bool clearFailure = false,
    CurrencyConversion? conversion,
    bool clearConversion = false,
    bool? converting,
    String? conversionError,
    bool clearConversionError = false,
  }) {
    return RatesState(
      rates: rates ?? this.rates,
      loading: loading ?? this.loading,
      failure: clearFailure ? null : failure ?? this.failure,
      conversion: clearConversion ? null : conversion ?? this.conversion,
      converting: converting ?? this.converting,
      conversionError: clearConversionError
          ? null
          : conversionError ?? this.conversionError,
    );
  }
}

/// Tasas de cambio y conversor (EXT-001). Una lectura al entrar y otra por
/// cada conversión que pide el usuario: nunca en bucle.
final ratesControllerProvider =
    NotifierProvider.autoDispose<RatesController, RatesState>(
      RatesController.new,
    );

class RatesController extends Notifier<RatesState> {
  @override
  RatesState build() {
    Future.microtask(() {
      if (ref.mounted) refresh();
    });
    return const RatesState(loading: true);
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearFailure: true);
    try {
      final rates = await ref
          .read(exchangeRatesRepositoryProvider)
          .fetchRates();
      if (!ref.mounted) return;
      state = state.copyWith(rates: rates, loading: false);
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, failure: e);
    }
  }

  /// Valida [amountText] y pide la conversión a la API.
  Future<void> convert({
    required String amountText,
    required String de,
    required String a,
  }) async {
    if (state.converting) return;
    final text = amountText.trim();
    if (DecimalAmount.hasTooManyDecimals(text)) {
      state = state.copyWith(
        conversionError: 'Usa hasta 2 decimales.',
        clearConversion: true,
      );
      return;
    }
    final amount = DecimalAmount.parse(text);
    if (amount == null || amount <= 0) {
      state = state.copyWith(
        conversionError: 'Escribe un monto mayor que 0, por ejemplo 100.',
        clearConversion: true,
      );
      return;
    }
    if (de == a) {
      state = state.copyWith(
        conversionError: 'Elige dos monedas distintas.',
        clearConversion: true,
      );
      return;
    }

    state = state.copyWith(
      converting: true,
      clearConversion: true,
      clearConversionError: true,
    );
    try {
      final result = await ref
          .read(exchangeRatesRepositoryProvider)
          .convert(montoCentesimas: amount, de: de, a: a);
      if (!ref.mounted) return;
      final conversion = result.conversion;
      state = state.copyWith(
        rates: result,
        converting: false,
        conversion: conversion,
        conversionError: conversion == null
            ? 'La API no devolvió la conversión.'
            : null,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(converting: false, conversionError: e.message);
    }
  }
}
