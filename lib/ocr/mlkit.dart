import 'dart:math';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_types.dart';

/// OCR en el propio teléfono con ML Kit (modelo latino incluido en la app,
/// sin conexión ni claves).
Future<List<OcrWord>> reconocerConMlKit(String path) async {
  final r = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final res = await r.processImage(InputImage.fromFilePath(path));
    return [
      for (final b in res.blocks)
        for (final l in b.lines)
          for (final e in l.elements) _palabra(e),
    ];
  } finally {
    await r.close();
  }
}

OcrWord _palabra(TextElement e) {
  final pts = [
    for (final p in e.cornerPoints) Point(p.x.toDouble(), p.y.toDouble())
  ];
  if (pts.length != 4) {
    final b = e.boundingBox;
    return OcrWord.box(e.text, b.left, b.top, b.right, b.bottom,
        confidence: e.confidence);
  }
  // Ordenar las esquinas según el ángulo del texto (por si vienen
  // empezando por la esquina de la imagen y no por la del texto).
  final ang = e.angle ?? _anguloArista(pts);
  var mejor = pts;
  var dif = double.infinity;
  for (var k = 0; k < 4; k++) {
    final rot = [for (var i = 0; i < 4; i++) pts[(i + k) % 4]];
    final a = _anguloArista(rot);
    var d = (a - ang).abs() % 360;
    if (d > 180) d = 360 - d;
    if (d < dif) {
      dif = d;
      mejor = rot;
    }
  }
  return OcrWord(e.text, mejor, confidence: e.confidence);
}

/// Ángulo en grados de la primera arista (arriba-izq → arriba-der).
double _anguloArista(List<Point<double>> p) =>
    atan2(p[1].y - p[0].y, p[1].x - p[0].x) * 180 / pi;
