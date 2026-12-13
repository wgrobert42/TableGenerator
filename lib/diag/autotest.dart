// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../ocr/mlkit.dart';
import '../ocr/scanner.dart';

/// Solo en la compilación de diagnóstico (--dart-define=AUTOTEST=true):
/// lee una hoja de prueba con el OCR real del teléfono y deja el resultado
/// en el registro (logcat), para comprobarlo en un emulador sin tocar nada.
const autotest = bool.fromEnvironment('AUTOTEST');

Future<void> ejecutarAutotest() async {
  try {
    final tmp = (await getTemporaryDirectory()).path;
    final datos = await rootBundle.load('assets/diag/hoja.jpg');
    final foto = File('$tmp/autotest.jpg');
    await foto.writeAsBytes(datos.buffer.asUint8List(), flush: true);

    final palabras = await reconocerConMlKit(foto.path);
    print('AUTOTEST_PALABRAS ${palabras.length}');
    for (final w in palabras) {
      final c = w.corners
          .map((p) => '${p.x.round()},${p.y.round()}')
          .join(' ');
      print('AUTOTEST_W ${w.text}|$c');
    }

    final r = await escanearFoto(foto.path,
        reconocer: reconocerConMlKit, carpetaTmp: tmp);
    final h = r.hoja;
    print('AUTOTEST_HOJA cliente=${h.cliente} partida=${h.partida} '
        'fecha=${h.fecha} notas=${r.notas}');
    for (final j in h.juegos) {
      print('AUTOTEST_JUEGO ${j.nombre} total=${j.totalImpreso}');
      for (final f in j.filas) {
        print('AUTOTEST_FILA ${f.ancho} x ${f.alto} = ${f.cantidad} '
            '(${f.m2Impreso})');
      }
    }
    print('AUTOTEST_OK filas=${h.filas}');
  } catch (e, s) {
    print('AUTOTEST_ERROR $e');
    print('$s');
  }
  print('AUTOTEST_FIN');
}
