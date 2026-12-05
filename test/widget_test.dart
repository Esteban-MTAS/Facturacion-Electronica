import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:facturacion_electronica/app/app.dart';

void main() {
  testWidgets('La aplicación inicia correctamente', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FacturacionApp()));

    await tester.pumpAndSettle();

    expect(find.text('Facturación Electrónica'), findsOneWidget);
  });
}
