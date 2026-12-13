import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:image/image.dart' as img;

import '../logic/verify.dart';
import 'ocr_types.dart';
import 'table_parser.dart';

/// Lee el texto de una imagen (ML Kit en el teléfono; un doble en tests).
typedef Reconocer = Future<List<OcrWord>> Function(String path);

class ResultadoEscaneo {
  ResultadoEscaneo(this.hoja, this.fotoPath, this.notas);

  final ParsedSheet hoja;

  /// Foto preparada (y girada si hizo falta) para revisarla.
  final String? fotoPath;
  final List<String> notas;
}

/// Lado largo máximo de la foto que se pasa al OCR.
const ladoMax = 2400;

/// Prepara la foto, la lee y, si la lectura no cuadra, prueba girándola.
/// Se queda con la orientación que mejor lectura da.
Future<ResultadoEscaneo> escanearFoto(
  String origen, {
  required Reconocer reconocer,
  required String carpetaTmp,
  void Function(String mensaje)? progreso,
}) async {
  final base = '$carpetaTmp/escaneo-${DateTime.now().millisecondsSinceEpoch}';
  progreso?.call('Preparando la foto…');
  final p0 = '$base-0.jpg';
  await Isolate.run(() => _preparar(origen, p0, 0));

  progreso?.call('Leyendo la tabla…');
  final intentos = <(int, String, ParsedSheet)>[
    (0, p0, parseSheet(await reconocer(p0))),
  ];
  if (!_suficiente(intentos.first.$3)) {
    for (final giro in const [90, 270, 180]) {
      progreso?.call('Probando con la foto girada…');
      final pg = '$base-$giro.jpg';
      await Isolate.run(() => _preparar(p0, pg, giro));
      final h = parseSheet(await reconocer(pg));
      intentos.add((giro, pg, h));
      if (_suficiente(h)) break;
    }
  }

  var mejor = intentos.first;
  for (final i in intentos) {
    if (i.$3.score > mejor.$3.score) mejor = i;
  }
  final (giro, path, hoja) = mejor;
  for (final i in intentos) {
    if (i.$2 != path) File(i.$2).delete().ignore();
  }

  String primero(String Function(ParsedSheet) f) => [
        f(hoja),
        for (final i in intentos) f(i.$3)
      ].firstWhere((s) => s.isNotEmpty, orElse: () => '');

  final notas = <String>[
    if (hoja.filas == 0)
      'No se encontró ninguna tabla en la foto. Prueba con buena luz, '
          'la hoja entera, recta y sin sombras, o rellénala a mano.'
    else if (giro != 0)
      'La foto estaba girada: se ha leído girándola.',
  ];
  return ResultadoEscaneo(
    ParsedSheet(
      cliente: hoja.cliente,
      partida: primero((h) => h.partida),
      fecha: primero((h) => h.fecha),
      juegos: hoja.juegos,
      ocr: hoja.ocr,
    ),
    path,
    notas,
  );
}

/// Lectura que no hace falta repetir: hay filas y nada contradice la hoja.
bool _suficiente(ParsedSheet h) {
  if (h.filas == 0) return false;
  final r = verificar(h.juegos);
  return r.mal == 0 && r.totalesMal.isEmpty;
}

/// Decodifica, aplica la orientación EXIF, reduce y gira. Lanza
/// [FormatException] si el archivo no es una imagen.
Future<void> _preparar(String origen, String destino, int giro) async {
  final bytes = await File(origen).readAsBytes();
  var im = img.decodeImage(bytes);
  if (im == null) throw const FormatException('El archivo no es una imagen.');
  im = img.bakeOrientation(im);
  final lado = max(im.width, im.height);
  if (lado > ladoMax) {
    im = im.width >= im.height
        ? img.copyResize(im,
            width: ladoMax, interpolation: img.Interpolation.average)
        : img.copyResize(im,
            height: ladoMax, interpolation: img.Interpolation.average);
  }
  if (giro != 0) im = img.copyRotate(im, angle: giro);
  await File(destino).writeAsBytes(img.encodeJpg(im, quality: 90));
}
