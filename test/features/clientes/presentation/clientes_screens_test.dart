import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:facturacion_electronica/app/app_theme.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/clientes/application/cliente_providers.dart';
import 'package:facturacion_electronica/features/clientes/domain/entities/cliente.dart';
import 'package:facturacion_electronica/features/clientes/domain/entities/contribuyente.dart';
import 'package:facturacion_electronica/features/clientes/presentation/cliente_routes.dart';
import 'package:facturacion_electronica/features/clientes/presentation/screens/cliente_form_screen.dart';
import 'package:facturacion_electronica/features/clientes/presentation/screens/clientes_list_screen.dart';

import '../../../support/cliente_test_doubles.dart';

void main() {
  late FakeClienteRepository repository;

  setUp(() => repository = FakeClienteRepository());

  Future<void> pumpApp(WidgetTester tester, {Size? size}) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const ClientesListScreen()),
        GoRoute(
          path: ClienteRoutes.nuevo,
          builder: (_, _) => const ClienteFormScreen(),
        ),
        GoRoute(
          path: ClienteRoutes.editarPattern,
          builder: (_, state) =>
              ClienteFormScreen(cliente: state.extra as Cliente?),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [clienteRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
  }

  group('lista', () {
    testWidgets('cargando y luego datos', (tester) async {
      await pumpApp(tester);
      expect(find.text('Cargando clientes...'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.text('EMPRESA EJEMPLO SRL'), findsOneWidget);
      expect(find.text('RNC 131880681'), findsOneWidget);
      expect(find.text('Sin RNC'), findsOneWidget);
      expect(find.text('2 clientes'), findsOneWidget);
    });

    testWidgets('estado vacío invita a agregar', (tester) async {
      repository.clientes = [];
      await pumpApp(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('Aún no tienes clientes'), findsOneWidget);
      expect(find.text('Agregar cliente'), findsOneWidget);
    });

    testWidgets('error muestra el mensaje y Reintentar recupera', (
      tester,
    ) async {
      repository.failure = const ApiException(message: 'Sin conexión');
      await pumpApp(tester);
      await tester.pumpAndSettle();

      expect(find.text('Sin conexión'), findsOneWidget);

      repository.failure = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('EMPRESA EJEMPLO SRL'), findsOneWidget);
    });

    testWidgets('buscar filtra y avisa cuando no hay resultados', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ana');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(repository.ultimaBusqueda, 'ana');
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('EMPRESA EJEMPLO SRL'), findsNothing);
      expect(find.text('1 resultados'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No hay clientes con ese dato'),
        findsOneWidget,
      );
    });

    testWidgets('eliminar pide confirmación y quita el cliente', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Eliminar a Ana Pérez'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Esta acción no se puede deshacer'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Ana Pérez'), findsOneWidget);

      await tester.tap(find.byTooltip('Eliminar a Ana Pérez'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();

      expect(find.text('Ana Pérez'), findsNothing);
      expect(find.text('Cliente eliminado.'), findsOneWidget);
    });

    testWidgets('si falla eliminar muestra el mensaje y conserva la lista', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      repository.failure = const ApiException(message: 'No encontrado');

      await tester.tap(find.byTooltip('Eliminar a Ana Pérez'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();

      expect(find.text('No encontrado'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
    });

    testWidgets('sin overflow en pantalla pequeña con nombre largo', (
      tester,
    ) async {
      repository.clientes = [
        const Cliente(
          id: '1',
          nombre: 'COMPAÑÍA DOMINICANA DE SERVICIOS INDUSTRIALES Y COMERCIALES DEL CARIBE SRL',
          rncCedula: '131880681',
          telefono: '809-555-1234',
        ),
      ];
      await pumpApp(tester, size: const Size(320, 568));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('formulario', () {
    test('validarRnc: opcional, 9 u 11 dígitos', () {
      expect(validarRnc(null), isNull);
      expect(validarRnc('  '), isNull);
      expect(validarRnc('131880681'), isNull);
      expect(validarRnc('40212345678'), isNull);
      expect(validarRnc('12345'), isNotNull);
      expect(validarRnc('1318806810'), isNotNull);
      expect(validarRnc('13188068a'), isNotNull);
    });

    test('validarCorreo: opcional y con formato', () {
      expect(validarCorreo(''), isNull);
      expect(validarCorreo('a@b.com'), isNull);
      expect(validarCorreo('a@b'), isNotNull);
      expect(validarCorreo('sin arroba'), isNotNull);
    });

    testWidgets('nombre obligatorio y RNC inválido bloquean el envío', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo cliente'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'RNC o cédula (opcional)'),
        '123',
      );
      await tester.ensureVisible(find.text('Crear cliente'));
      await tester.tap(find.text('Crear cliente'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe el nombre o la razón social.'), findsOneWidget);
      expect(find.textContaining('9 dígitos'), findsOneWidget);
      expect(repository.clientes.length, 2);
    });

    testWidgets('crear cliente vuelve a la lista con el nuevo cliente', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo cliente'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre completo'),
        'Carlos Gómez',
      );
      await tester.ensureVisible(find.text('Crear cliente'));
      await tester.tap(find.text('Crear cliente'));
      await tester.pumpAndSettle();

      expect(find.text('Carlos Gómez'), findsOneWidget);
      expect(find.text('3 clientes'), findsOneWidget);
    });

    testWidgets('error de la API se muestra y se queda en el formulario', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo cliente'));
      await tester.pumpAndSettle();
      repository.failure = const ApiException(
        message: 'El RNC ya existe',
        statusCode: 409,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre completo'),
        'Duplicado',
      );
      await tester.ensureVisible(find.text('Crear cliente'));
      await tester.tap(find.text('Crear cliente'));
      await tester.pumpAndSettle();

      expect(find.text('El RNC ya existe'), findsOneWidget);
      expect(find.text('Crear cliente'), findsOneWidget);
    });

    Future<void> abrirNuevo(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo cliente'));
      await tester.pumpAndSettle();
    }

    Future<void> consultar(WidgetTester tester, String rnc) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'RNC o cédula (opcional)'),
        rnc,
      );
      await tester.ensureVisible(find.text('Consultar en la DGII'));
      await tester.tap(find.text('Consultar en la DGII'));
      await tester.pumpAndSettle();
    }

    TextFormField campo(WidgetTester tester, String etiqueta) => tester
        .widget<TextFormField>(find.widgetWithText(TextFormField, etiqueta));

    testWidgets('consultar RNC completa el nombre vacío', (tester) async {
      await abrirNuevo(tester);

      await consultar(tester, '131880681');

      expect(repository.rncCalls, 1);
      expect(
        campo(tester, 'Nombre completo').controller!.text,
        'EMPRESA DGII SRL',
      );
      expect(find.text('Datos completados desde la DGII.'), findsOneWidget);
    });

    testWidgets('con otro nombre escrito ofrece usar el de la DGII', (
      tester,
    ) async {
      await abrirNuevo(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre completo'),
        'Mi nombre',
      );

      await consultar(tester, '131880681');

      expect(campo(tester, 'Nombre completo').controller!.text, 'Mi nombre');
      await tester.tap(find.text('Usar nombre'));
      await tester.pump();
      expect(
        campo(tester, 'Nombre completo').controller!.text,
        'EMPRESA DGII SRL',
      );
    });

    testWidgets('avisa si el contribuyente no está activo', (tester) async {
      repository.contribuyente = const Contribuyente(
        rnc: '131880681',
        nombre: 'EMPRESA DGII SRL',
        estado: 'SUSPENDIDO',
      );
      await abrirNuevo(tester);

      await consultar(tester, '131880681');

      expect(
        find.textContaining('Estado en la DGII: SUSPENDIDO'),
        findsOneWidget,
      );
    });

    testWidgets('RNC vacío o inválido no llama a la API', (tester) async {
      await abrirNuevo(tester);

      await consultar(tester, '');
      expect(
        find.text('Escribe el RNC o la cédula para consultarlo.'),
        findsOneWidget,
      );

      await consultar(tester, '123');
      expect(find.textContaining('9 dígitos'), findsWidgets);
      expect(repository.rncCalls, 0);
    });

    testWidgets('404 muestra que no existe en la DGII', (tester) async {
      repository.failure = const ApiException(
        message: 'No encontrado',
        statusCode: 404,
      );
      await abrirNuevo(tester);

      await consultar(tester, '131880681');

      expect(find.textContaining('No se encontró ese RNC'), findsOneWidget);
    });

    testWidgets('429 muestra el mensaje de la API', (tester) async {
      repository.failure = const ApiException(
        message: 'Demasiadas solicitudes. Espera 10 s.',
        statusCode: 429,
        retryAfter: 10,
      );
      await abrirNuevo(tester);

      await consultar(tester, '131880681');

      expect(find.text('Demasiadas solicitudes. Espera 10 s.'), findsOneWidget);
    });

    testWidgets('editar precarga los datos', (tester) async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('EMPRESA EJEMPLO SRL'));
      await tester.pumpAndSettle();

      expect(find.text('Editar cliente'), findsOneWidget);
      expect(find.text('131880681'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
    });
  });
}
