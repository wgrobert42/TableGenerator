import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:partidas/logic/verify.dart';
import 'package:partidas/ocr/ocr_types.dart';
import 'package:partidas/ocr/scanner.dart';

import 'ocr_helpers.dart';

void main() {
  late Directory dir;
  late String foto;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('scanner_test');
    foto = '${dir.path}/foto.jpg';
    File(foto).writeAsBytesSync(
        img.encodeJpg(img.Image(width: 3000, height: 1000)));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('lectura buena a la primera: una sola pasada y foto reducida', () async {
    final llamadas = <String>[];
    final r = await escanearFoto(foto, carpetaTmp: dir.path,
        reconocer: (p) async {
      llamadas.add(p);
      return greeyWords();
    });
    expect(llamadas, hasLength(1));
    expect(verificar(r.hoja.juegos).todoVerificado, isTrue);
    expect(r.notas, isEmpty);
    final preparada = img.decodeImage(File(r.fotoPath!).readAsBytesSync())!;
    expect(preparada.width, 2400);
    expect(preparada.height, 800);
  });

  test('foto de lado: prueba girada y se queda con la lectura buena',
      () async {
    var n = 0;
    final r = await escanearFoto(foto, carpetaTmp: dir.path,
        reconocer: (p) async {
      n++;
      // El OCR solo entiende la foto cuando se gira 90°.
      return p.endsWith('-90.jpg')
          ? greeyWords()
          : [OcrWord.box('ruido', 0, 0, 50, 20)];
    });
    expect(n, 2);
    expect(r.fotoPath, endsWith('-90.jpg'));
    expect(r.hoja.filas, 6);
    expect(r.notas.single, contains('girada'));
    // Las cajas de las filas son las de la lectura elegida.
    expect(r.hoja.ocr.keys.toSet(),
        {for (final f in r.hoja.juegos.single.filas) f.id});
    final g = img.decodeImage(File(r.fotoPath!).readAsBytesSync())!;
    expect([g.width, g.height], [800, 2400]);
  });

  test('nada legible: prueba las 4 orientaciones y avisa', () async {
    var n = 0;
    final r = await escanearFoto(foto, carpetaTmp: dir.path,
        reconocer: (p) async {
      n++;
      return const [];
    });
    expect(n, 4);
    expect(r.hoja.filas, 0);
    expect(r.notas.single, contains('No se encontró'));
  });

  test('archivo que no es imagen lanza FormatException', () async {
    final malo = '${dir.path}/malo.jpg';
    File(malo).writeAsStringSync('no soy una foto');
    await expectLater(
        escanearFoto(malo,
            carpetaTmp: dir.path, reconocer: (_) async => const []),
        throwsFormatException);
  });
}
