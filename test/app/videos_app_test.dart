// COM-002: pruebas de widget del módulo de videos con la aplicación completa.
//
// API simulada (repositorio en memoria) y reproductor simulado (sin
// WebView): ninguna llamada real. La reproducción real en Android se prueba
// en el emulador (docs/VIDEO_MODULE.md).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/app/routes/app_router.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/login_screen.dart';
import 'package:facturacion_electronica/features/videos/application/video_playback.dart';
import 'package:facturacion_electronica/features/videos/application/video_providers.dart';
import 'package:facturacion_electronica/features/videos/presentation/screens/video_player_screen.dart';
import 'package:facturacion_electronica/features/videos/presentation/screens/videos_screen.dart';
import 'package:facturacion_electronica/features/videos/presentation/video_routes.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../support/app_test_harness.dart';
import '../support/video_test_doubles.dart';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;

  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Inicia sesión (repositorio simulado) y abre el catálogo desde Dashboard.
Future<(AppTestHarness, VideoTestDoubles)> _openCatalog(
  WidgetTester tester, {
  void Function(VideoTestDoubles videos)? setup,
}) async {
  final videos = VideoTestDoubles();
  setup?.call(videos);

  final app = AppTestHarness(extraOverrides: videos.overrides);
  await app.pumpApp(tester);

  await tester.enterText(_field('Correo'), 'prueba@example.com');
  await tester.enterText(_field('Contraseña'), 'clave_simulada');
  await _tapText(tester, 'Entrar');

  expect(find.byType(MainShell), findsOneWidget);

  await _tapText(tester, 'Ver videos de facturación');

  // Tras `push`, la URI del router informa la ruta base: se comprueba la
  // pantalla visible.
  expect(find.byType(VideosScreen), findsOneWidget);

  return (app, videos);
}

/// Abre un video. El reproductor simulado empieza en «cargando» (con un
/// indicador animado), así que se avanza la transición sin `pumpAndSettle`.
Future<FakeVideoPlayback> _openVideo(
  WidgetTester tester,
  VideoTestDoubles videos,
  String nombre, {
  VideoPlaybackStatus initial = VideoPlaybackStatus.ready,
}) async {
  await tester.tap(find.text(nombre));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  expect(find.byType(VideoPlayerScreen), findsOneWidget);

  final playback = videos.lastPlayback;
  playback.emit(initial);
  await tester.pumpAndSettle();

  return playback;
}

void main() {
  group('Catálogo de videos', () {
    testWidgets('Desde Dashboard: lista con títulos y miniaturas', (
      tester,
    ) async {
      final thumbnail = Uri.parse(
        'https://img.youtube.com/vi/abcdefghij1/hqdefault.jpg',
      );

      final (app, videos) = await _openCatalog(
        tester,
        setup: (videos) => videos.repository.videos = [
          fakeVideo(1, miniatura: thumbnail),
          fakeVideo(2),
        ],
      );

      expect(videos.repository.calls, 1);
      expect(find.text('Video de prueba 1'), findsOneWidget);
      expect(find.text('Video de prueba 2'), findsOneWidget);

      // La miniatura se pide a la URL del contrato.
      final image = tester.widget<Image>(find.byType(Image).first);
      expect((image.image as ResizeImage).imageProvider, isA<NetworkImage>());
      expect(
        ((image.image as ResizeImage).imageProvider as NetworkImage).url,
        thumbnail.toString(),
      );

      // Sin miniatura (video 2) y con la descarga fallida (las pruebas no
      // tienen red: HTTP 400) se muestra el marcador.
      expect(find.text('Miniatura no disponible'), findsNWidgets(2));

      // Volver y entrar de nuevo no repite la solicitud.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tapText(tester, 'Ver videos de facturación');
      expect(videos.repository.calls, 1);

      await app.dispose(tester);
    });

    testWidgets('Catálogo vacío con opción de actualizar', (tester) async {
      final (app, videos) = await _openCatalog(
        tester,
        setup: (videos) => videos.repository.videos = [],
      );

      expect(find.text('No hay videos disponibles por ahora.'), findsOneWidget);

      videos.repository.videos = [fakeVideo(3)];
      await _tapText(tester, 'Actualizar');

      expect(videos.repository.calls, 2);
      expect(find.text('Video de prueba 3'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Error de conexión y reintento', (tester) async {
      final (app, videos) = await _openCatalog(
        tester,
        setup: (videos) => videos.repository.failure = const ApiException(
          message: 'No se pudo establecer conexión.',
        ),
      );

      expect(find.text('No se pudo establecer conexión.'), findsOneWidget);
      expect(find.text('Video de prueba 1'), findsNothing);

      videos.repository.failure = null;
      await _tapText(tester, 'Reintentar');

      expect(videos.repository.calls, 2);
      expect(find.text('Video de prueba 1'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Si la actualización falla se conservan los videos', (
      tester,
    ) async {
      final (app, videos) = await _openCatalog(tester);

      videos.repository.failure = const ApiException(
        message: 'Demasiadas solicitudes. Intenta más tarde.',
        statusCode: 429,
        retryAfter: 60,
      );
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Demasiadas solicitudes. Intenta más tarde.'),
        findsOneWidget,
      );
      expect(find.text('Video de prueba 1'), findsOneWidget);

      await app.dispose(tester);
    });
  });

  group('Reproducción', () {
    testWidgets('Reproducir y pausar desde el catálogo', (tester) async {
      final (app, videos) = await _openCatalog(tester);
      final playback = await _openVideo(tester, videos, 'Video de prueba 1');

      expect(playback.video.id, 'video-1');
      expect(find.byKey(const ValueKey('fake-player-video-1')), findsOneWidget);
      expect(find.text('Listo para reproducir'), findsOneWidget);

      await _tapText(tester, 'Reproducir');
      expect(playback.playCalls, 1);
      expect(find.text('Reproduciendo'), findsOneWidget);
      expect(
        app.container.read(videoPlaybackRegistryProvider).active,
        same(playback),
      );

      await _tapText(tester, 'Pausar');
      expect(playback.pauseCalls, 1);
      expect(find.text('En pausa'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Error de reproducción: mensaje, reintento y abrir fuera', (
      tester,
    ) async {
      final (app, videos) = await _openCatalog(tester);
      final playback = await _openVideo(tester, videos, 'Video de prueba 2');

      playback.emit(
        VideoPlaybackStatus.error,
        errorMessage: 'El video no está disponible.',
      );
      await tester.pumpAndSettle();

      expect(find.text('El video no está disponible.'), findsOneWidget);
      expect(find.text('Error de reproducción'), findsOneWidget);
      expect(find.text('Reproducir'), findsNothing);

      await _tapText(tester, 'Abrir en YouTube');
      expect(videos.launcher.opened, [playback.video.url]);

      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(playback.reloadCalls, 1);

      playback.emit(VideoPlaybackStatus.ready);
      await tester.pumpAndSettle();
      expect(find.text('Reproducir'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Sin aplicación para abrir el video: aviso', (tester) async {
      final (app, videos) = await _openCatalog(tester);
      videos.launcher.result = false;
      await _openVideo(tester, videos, 'Video de prueba 1');

      await _tapText(tester, 'Abrir en YouTube');

      expect(find.text('No se pudo abrir el video.'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Al volver al catálogo se libera el reproductor', (
      tester,
    ) async {
      final (app, videos) = await _openCatalog(tester);
      final playback = await _openVideo(tester, videos, 'Video de prueba 1');

      await _tapText(tester, 'Reproducir');

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(VideosScreen), findsOneWidget);
      expect(playback.disposed, isTrue);
      expect(app.container.read(videoPlaybackRegistryProvider).active, isNull);

      await app.dispose(tester);
    });

    testWidgets('En segundo plano el video se pausa', (tester) async {
      final (app, videos) = await _openCatalog(tester);
      final playback = await _openVideo(tester, videos, 'Video de prueba 1');

      await _tapText(tester, 'Reproducir');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();

      expect(playback.pauseCalls, 1);
      expect(playback.disposed, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      // Al volver no se reanuda sola.
      expect(playback.playCalls, 1);
      expect(find.text('En pausa'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Otra pantalla encima pausa el video', (tester) async {
      final (app, videos) = await _openCatalog(tester);
      final playback = await _openVideo(tester, videos, 'Video de prueba 1');

      await _tapText(tester, 'Reproducir');

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Otra pantalla')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Otra pantalla'), findsOneWidget);
      expect(playback.pauseCalls, 1);

      await app.dispose(tester);
    });

    testWidgets('Cerrar sesión libera el reproductor y vuelve al login', (
      tester,
    ) async {
      final (app, videos) = await _openCatalog(tester);
      final playback = await _openVideo(tester, videos, 'Video de prueba 1');

      await app.container.read(authControllerProvider.notifier).logout();
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(playback.disposed, isTrue);

      await app.dispose(tester);
    });

    testWidgets('Video inexistente: aviso y regreso al catálogo', (
      tester,
    ) async {
      final (app, _) = await _openCatalog(tester);

      app.container
          .read(appRouterProvider)
          .push(VideoRoutes.player('no-existe'));
      await tester.pumpAndSettle();

      expect(find.text('Este video ya no está disponible.'), findsOneWidget);

      await _tapText(tester, 'Ver videos');
      expect(find.byType(VideosScreen), findsOneWidget);

      await app.dispose(tester);
    });
  });
}
