import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/videos/data/models/video_model.dart';

Map<String, dynamic> _item({
  Object? id = 'v1',
  Object? nombre = 'Qué es la facturación electrónica',
  Object? codigo = 'oPc71x6FSCE',
  Object? url = 'https://www.youtube.com/watch?v=oPc71x6FSCE',
  Object? embed = 'https://www.youtube.com/embed/oPc71x6FSCE',
  Object? miniatura = 'https://img.youtube.com/vi/oPc71x6FSCE/hqdefault.jpg',
}) {
  return {
    'id': id,
    'nombre': nombre,
    'codigo_youtube': codigo,
    'url': url,
    'embed': embed,
    'miniatura': miniatura,
  };
}

void main() {
  group('VideoModel.listFromResponse (contrato GET /videos)', () {
    test('convierte todas las propiedades del contrato', () {
      final videos = VideoModel.listFromResponse({
        'ok': true,
        'videos': [_item()],
      });

      expect(videos, hasLength(1));

      final video = videos.single;
      expect(video.id, 'v1');
      expect(video.nombre, 'Qué es la facturación electrónica');
      expect(video.codigoYoutube, 'oPc71x6FSCE');
      expect(
        video.url,
        Uri.parse('https://www.youtube.com/watch?v=oPc71x6FSCE'),
      );
      expect(
        video.miniatura,
        Uri.parse('https://img.youtube.com/vi/oPc71x6FSCE/hqdefault.jpg'),
      );
    });

    test('un catálogo vacío es válido', () {
      expect(VideoModel.listFromResponse({'ok': true, 'videos': []}), isEmpty);
    });

    test('rechaza respuestas que no cumplen el contrato', () {
      for (final data in <Object?>[
        null,
        'texto',
        [],
        {'ok': false, 'videos': []},
        {'videos': []},
        {'ok': true},
        {'ok': true, 'videos': 'no-es-lista'},
        {'ok': true, 'videos': null},
      ]) {
        expect(
          () => VideoModel.listFromResponse(data),
          throwsFormatException,
          reason: '$data',
        );
      }
    });

    test('descarta videos sin código de YouTube válido', () {
      final videos = VideoModel.listFromResponse({
        'ok': true,
        'videos': [
          _item(id: 'sin-codigo', codigo: null),
          _item(id: 'corto', codigo: 'abc'),
          _item(id: 'caracteres', codigo: 'oPc71x6FSC!'),
          'no-es-un-objeto',
          _item(id: 'valido'),
        ],
      });

      expect(videos.map((v) => v.id), ['valido']);
    });

    test('rechaza la respuesta si ningún video es válido', () {
      expect(
        () => VideoModel.listFromResponse({
          'ok': true,
          'videos': [_item(codigo: '')],
        }),
        throwsFormatException,
      );
    });

    test('miniatura ausente, vacía o sin https queda sin miniatura', () {
      for (final miniatura in <Object?>[
        null,
        '',
        'http://img.youtube.com/vi/oPc71x6FSCE/hqdefault.jpg',
        'no es una url',
        42,
      ]) {
        final video = VideoModel.tryParse(_item(miniatura: miniatura));

        expect(video, isNotNull);
        expect(video!.miniatura, isNull, reason: '$miniatura');
      }
    });

    test('url sin https no se ofrece para abrir externamente', () {
      final video = VideoModel.tryParse(_item(url: 'javascript:alert(1)'));

      expect(video!.url, isNull);
    });

    test('nombre vacío usa un título por defecto e id ausente usa el '
        'código', () {
      final video = VideoModel.tryParse(_item(id: null, nombre: '  '));

      expect(video!.nombre, VideoModel.untitled);
      expect(video.id, 'oPc71x6FSCE');
    });

    test('ids repetidos: se conserva el primero', () {
      final videos = VideoModel.listFromResponse({
        'ok': true,
        'videos': [
          _item(id: 'v1', nombre: 'Primero'),
          _item(id: 'v1', nombre: 'Duplicado'),
        ],
      });

      expect(videos.single.nombre, 'Primero');
    });

    test('id numérico se convierte a texto', () {
      expect(VideoModel.tryParse(_item(id: 7))!.id, '7');
    });
  });
}
