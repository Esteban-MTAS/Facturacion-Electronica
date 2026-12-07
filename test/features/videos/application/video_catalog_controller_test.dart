import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/videos/application/video_catalog_controller.dart';
import 'package:facturacion_electronica/features/videos/application/video_playback.dart';
import 'package:facturacion_electronica/features/videos/application/video_providers.dart';

import '../../../support/video_test_doubles.dart';

void main() {
  late FakeVideoRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeVideoRepository();
    container = ProviderContainer(
      overrides: [videoRepositoryProvider.overrideWithValue(repository)],
    );
  });

  tearDown(() => container.dispose());

  /// Espera a que termine la carga inicial (programada en una microtarea).
  Future<VideoCatalogState> settle() async {
    container.read(videoCatalogProvider);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    return container.read(videoCatalogProvider);
  }

  test('carga inicial correcta', () async {
    expect(container.read(videoCatalogProvider).loading, isTrue);

    final state = await settle();

    expect(state.loaded, isTrue);
    expect(state.loading, isFalse);
    expect(state.failure, isNull);
    expect(state.videos.map((v) => v.id), ['video-1', 'video-2']);
    expect(state.findById('video-2')?.nombre, 'Video de prueba 2');
    expect(repository.calls, 1);
  });

  test('catálogo vacío', () async {
    repository.videos = [];

    final state = await settle();

    expect(state.isEmpty, isTrue);
  });

  test('error y reintento correcto', () async {
    repository.failure = const ApiException(
      message: 'No se pudo establecer conexión.',
    );

    var state = await settle();

    expect(state.loaded, isFalse);
    expect(state.failure?.message, 'No se pudo establecer conexión.');

    repository.failure = null;
    await container.read(videoCatalogProvider.notifier).load();

    state = container.read(videoCatalogProvider);
    expect(state.loaded, isTrue);
    expect(state.failure, isNull);
    expect(repository.calls, 2);
  });

  test('toques repetidos no duplican la solicitud', () async {
    await settle();

    final gate = Completer<void>();
    repository.gate = gate;

    final notifier = container.read(videoCatalogProvider.notifier);
    final first = notifier.load();
    final second = notifier.load();
    final third = notifier.load();

    expect(container.read(videoCatalogProvider).loading, isTrue);

    gate.complete();
    await Future.wait([first, second, third]);

    expect(repository.calls, 2); // carga inicial + una actualización
  });

  test('si la actualización falla se conservan los videos', () async {
    await settle();

    repository.failure = const ApiException(
      message: 'Demasiadas solicitudes. Intenta más tarde.',
      statusCode: 429,
      retryAfter: 60,
    );

    await container.read(videoCatalogProvider.notifier).load();

    final state = container.read(videoCatalogProvider);
    expect(state.loaded, isTrue);
    expect(state.videos, hasLength(2));
    expect(state.failure?.isRateLimited, isTrue);
  });

  test('error inesperado se presenta con un mensaje genérico', () async {
    final container2 = ProviderContainer(
      overrides: [videoRepositoryProvider.overrideWithValue(_ThrowingRepo())],
    );
    addTearDown(container2.dispose);

    container2.read(videoCatalogProvider);
    await Future<void>.delayed(const Duration(milliseconds: 1));

    expect(
      container2.read(videoCatalogProvider).failure?.message,
      'No se pudieron cargar los videos.',
    );
  });

  group('VideoPlaybackRegistry', () {
    test('al reproducir otro video, el anterior se pausa', () async {
      final registry = VideoPlaybackRegistry();
      final first = FakeVideoPlayback(fakeVideo(1));
      final second = FakeVideoPlayback(fakeVideo(2));

      registry.activate(first);
      registry.activate(first);
      expect(first.pauseCalls, 0);

      registry.activate(second);
      expect(first.pauseCalls, 1);
      expect(registry.active, same(second));

      registry.release(first);
      expect(registry.active, same(second));

      registry.release(second);
      expect(registry.active, isNull);
    });
  });
}

class _ThrowingRepo extends FakeVideoRepository {
  @override
  Future<Never> fetchVideos() async => throw StateError('inesperado');
}
