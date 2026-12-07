// COM-002: reproducción de videos en un dispositivo o emulador Android.
//
// - El reproductor es el REAL (WebView con el IFrame Player API de YouTube).
// - La autenticación usa dobles: no se necesitan contraseñas.
// - La primera prueba consulta el catálogo REAL (`GET /videos`, una sola
//   solicitud) y solo se ejecuta si la APK de prueba se compiló con la
//   matrícula:
//
//     flutter test integration_test/android_video_test.dart -d <id> `
//       --dart-define-from-file=.env

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:facturacion_electronica/app/app.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:facturacion_electronica/features/videos/application/video_providers.dart';
import 'package:facturacion_electronica/features/videos/domain/entities/video.dart';
import 'package:facturacion_electronica/features/videos/presentation/screens/video_player_screen.dart';
import 'package:facturacion_electronica/features/videos/presentation/screens/videos_screen.dart';
import 'package:facturacion_electronica/features/videos/presentation/widgets/video_card.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../test/support/app_test_harness.dart';
import '../test/support/video_test_doubles.dart';

const _matricula = String.fromEnvironment('API_MATRICULA');

/// Pausa visible para capturar la pantalla desde `adb` (evidencia).
const _evidencePause = Duration(seconds: 4);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorageService storage;

  Future<void> wipe() async {
    await storage.delete(key: AuthLocalDataSource.sessionKey);
    await storage.delete(key: AuthLocalDataSource.pendingTerminationKey);
  }

  setUp(() async {
    final container = ProviderContainer();
    storage = container.read(secureStorageServiceProvider);
    container.dispose();
    await wipe();
  });

  tearDown(wipe);

  /// Avanza fotogramas hasta que aparece [finder] (sin `pumpAndSettle`: el
  /// WebView y los indicadores de carga no terminan de animarse).
  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final end = DateTime.now().add(timeout);

    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finder.evaluate().isNotEmpty) return;
    }

    fail('No apareció: $finder');
  }

  Future<void> hold(WidgetTester tester, String marker) async {
    debugPrint('[EVIDENCIA] $marker');
    final end = DateTime.now().add(_evidencePause);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<ProviderContainer> startApp(
    WidgetTester tester, {
    List<Override> videoOverrides = const [],
  }) async {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        authSessionRemoteDataSourceProvider.overrideWithValue(
          FakeSessionRemoteDataSource(),
        ),
        authLogoutRemoteDataSourceProvider.overrideWithValue(
          FakeLogoutRemote(),
        ),
        ...videoOverrides,
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FacturacionApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Correo'),
      'prueba@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contraseña'),
      'clave_simulada',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);

    await tester.tap(find.text('Ver videos de facturación'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(VideosScreen), findsOneWidget);

    return container;
  }

  testWidgets('Catálogo real, miniaturas y reproducción en el WebView', (
    tester,
  ) async {
    final container = await startApp(tester);

    // Catálogo real.
    await pumpUntil(tester, find.byType(VideoCard));
    final cards = find.byType(VideoCard).evaluate().length;
    debugPrint('[VIDEOS] Tarjetas visibles: $cards');
    expect(container.read(apiMatriculaProvider), isNotEmpty);

    // Miniaturas reales (img.youtube.com) cargadas en la primera tarjeta.
    final firstCard = find.byType(VideoCard).first;
    await hold(tester, 'catalogo');
    expect(
      find.descendant(
        of: firstCard,
        matching: find.text('Miniatura no disponible'),
      ),
      findsNothing,
    );

    await tester.tap(firstCard);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(VideoPlayerScreen), findsOneWidget);

    // Reproducción automática al abrir desde el catálogo.
    await pumpUntil(tester, find.text('Reproduciendo'));
    await hold(tester, 'reproduciendo');

    final registry = container.read(videoPlaybackRegistryProvider);
    expect(registry.active, isNotNull);

    // Pausar y reanudar.
    await tester.tap(find.text('Pausar'));
    await pumpUntil(tester, find.text('En pausa'));
    await hold(tester, 'pausa');

    await tester.tap(find.text('Reproducir'));
    await pumpUntil(tester, find.text('Reproduciendo'));

    // Segundo plano: el video se pausa.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await pumpUntil(tester, find.text('En pausa'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('En pausa'), findsOneWidget);

    // Volver: el reproductor se libera.
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VideosScreen), findsOneWidget);
    expect(find.byType(VideoPlayerScreen), findsNothing);
    expect(registry.active, isNull);
  }, skip: _matricula.isEmpty);

  testWidgets('Video inexistente: error de reproducción y reintento', (
    tester,
  ) async {
    final videos = VideoTestDoubles();
    // Código con formato válido que no corresponde a ningún video.
    videos.repository.videos = [
      Video(
        id: 'inexistente',
        nombre: 'Video inexistente',
        codigoYoutube: 'zzzzzzzzzz0',
        url: Uri.parse('https://www.youtube.com/watch?v=zzzzzzzzzz0'),
      ),
    ];

    await startApp(
      tester,
      // Catálogo simulado, reproductor real.
      videoOverrides: [
        videoRepositoryProvider.overrideWithValue(videos.repository),
      ],
    );

    await pumpUntil(tester, find.text('Video inexistente'));
    await tester.tap(find.text('Video inexistente'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await pumpUntil(tester, find.text('Error de reproducción'));
    await hold(tester, 'error');
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Abrir en YouTube'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(find.text('Cargando el reproductor…'), findsOneWidget);
    await pumpUntil(tester, find.text('Error de reproducción'));

    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VideosScreen), findsOneWidget);
  });
}
