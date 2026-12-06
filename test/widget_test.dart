import 'package:flutter_test/flutter_test.dart';

import 'support/app_test_harness.dart';

void main() {
  testWidgets('La aplicación inicia correctamente', (
    WidgetTester tester,
  ) async {
    final app = AppTestHarness();

    await app.pumpApp(tester);

    expect(find.text('Iniciar sesión'), findsOneWidget);

    await app.dispose(tester);
  });
}
