import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/clientes/data/models/cliente_model.dart';
import 'package:facturacion_electronica/features/clientes/data/models/cliente_request.dart';
import 'package:facturacion_electronica/features/clientes/data/models/contribuyente_model.dart';

void main() {
  group('ClienteModel.fromJson', () {
    test('JSON completo del contrato (campo rnc)', () {
      final cliente = ClienteModel.fromJson({
        'id': 'abc',
        'rnc': '131880681',
        'nombre': 'EMPRESA EJEMPLO SRL',
        'telefono': '809-555-1234',
        'correo': 'compras@ejemplo.com',
        'direccion': 'Av. Las Américas',
      });

      expect(cliente.id, 'abc');
      expect(cliente.rncCedula, '131880681');
      expect(cliente.telefono, '809-555-1234');
      expect(cliente.correo, 'compras@ejemplo.com');
      expect(cliente.direccion, 'Av. Las Américas');
    });

    test('rnc nulo y campos vacíos se tratan como ausentes', () {
      final cliente = ClienteModel.fromJson({
        'id': 7,
        'rnc': null,
        'nombre': 'Ana Pérez',
        'telefono': '  ',
        'correo': '',
      });

      expect(cliente.id, '7');
      expect(cliente.rncCedula, '');
      expect(cliente.telefono, isNull);
      expect(cliente.correo, isNull);
      expect(cliente.direccion, isNull);
    });

    test('sin id o sin nombre lanza FormatException', () {
      expect(
        () => ClienteModel.fromJson({'nombre': 'X'}),
        throwsFormatException,
      );
      expect(() => ClienteModel.fromJson({'id': '1'}), throwsFormatException);
      expect(
        () => ClienteModel.fromJson({'id': '1', 'nombre': 5}),
        throwsFormatException,
      );
    });
  });

  group('ClienteRequest.toJson', () {
    test('envía rnc (no rnc_cedula) y recorta espacios', () {
      final json = const ClienteRequest(
        nombre: '  Ana Pérez ',
        rncCedula: ' 40212345678 ',
        correo: 'ana@ejemplo.com',
      ).toJson();

      expect(json, {
        'nombre': 'Ana Pérez',
        'rnc': '40212345678',
        'correo': 'ana@ejemplo.com',
      });
      expect(json.containsKey('rnc_cedula'), isFalse);
    });

    test('omite los campos vacíos u opcionales', () {
      final json = const ClienteRequest(
        nombre: 'Ana',
        rncCedula: '',
        correo: '',
        telefono: '  ',
      ).toJson();

      expect(json, {'nombre': 'Ana'});
    });
  });

  group('ContribuyenteModel.fromJson', () {
    test('contrato completo', () {
      final c = ContribuyenteModel.fromJson({
        'rnc': '131880681',
        'nombre': ' EMPRESA EJEMPLO SRL ',
        'nombre_comercial': 'EJEMPLO',
        'categoria': 'X',
        'estado': 'ACTIVO',
        'actividad_economica': 'COMERCIO',
        'facturador_electronico': null,
      });

      expect(c.rnc, '131880681');
      expect(c.nombre, 'EMPRESA EJEMPLO SRL');
      expect(c.nombreComercial, 'EJEMPLO');
      expect(c.estado, 'ACTIVO');
      expect(c.actividadEconomica, 'COMERCIO');
    });

    test('solo nombre; el resto queda nulo', () {
      final c = ContribuyenteModel.fromJson({'nombre': 'Ana', 'estado': ''});

      expect(c.rnc, '');
      expect(c.estado, isNull);
      expect(c.nombreComercial, isNull);
    });

    test('sin nombre lanza FormatException', () {
      expect(
        () => ContribuyenteModel.fromJson({'rnc': '1'}),
        throwsFormatException,
      );
      expect(
        () => ContribuyenteModel.fromJson({'nombre': '  '}),
        throwsFormatException,
      );
    });
  });
}
