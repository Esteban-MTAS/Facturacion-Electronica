import 'package:facturacion_electronica/shared/media/device_services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isAllowedExternalUrl (QA-001)', () {
    test('acepta https, correo y WhatsApp', () {
      expect(
        isAllowedExternalUrl('https://factura.ia3x.com/apix/archivos/x'),
        isTrue,
      );
      expect(isAllowedExternalUrl('https://wa.me/?text=Factura'), isTrue);
      expect(isAllowedExternalUrl('mailto:?subject=Factura'), isTrue);
      expect(isAllowedExternalUrl('whatsapp://send?text=Factura'), isTrue);
      expect(
        isAllowedExternalUrl('  HTTPS://ecf.dgii.gov.do/consulta  '),
        isTrue,
      );
    });

    test('rechaza otros esquemas y enlaces vacíos', () {
      expect(isAllowedExternalUrl('http://factura.ia3x.com'), isFalse);
      expect(isAllowedExternalUrl('intent://scan#Intent;end'), isFalse);
      expect(isAllowedExternalUrl('file:///sdcard/a.pdf'), isFalse);
      expect(isAllowedExternalUrl('content://media/1'), isFalse);
      expect(isAllowedExternalUrl('javascript:alert(1)'), isFalse);
      expect(isAllowedExternalUrl('https:///sin-host'), isFalse);
      expect(isAllowedExternalUrl(''), isFalse);
      expect(isAllowedExternalUrl('texto sin esquema'), isFalse);
    });
  });
}
