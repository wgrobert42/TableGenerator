import 'dart:math';

import '../logic/campo.dart';

/// Una palabra leída por el OCR con sus 4 esquinas en orden de lectura:
/// arriba-izquierda, arriba-derecha, abajo-derecha, abajo-izquierda
/// (respecto al propio texto, aunque esté girado en la foto).
class OcrWord {
  OcrWord(this.text, this.corners, {this.confidence})
      : assert(corners.length == 4);

  factory OcrWord.box(String text, double l, double t, double r, double b,
          {double? confidence}) =>
      OcrWord(text, [Point(l, t), Point(r, t), Point(r, b), Point(l, b)],
          confidence: confidence);

  final String text;
  final List<Point<double>> corners;

  /// Seguridad del OCR (0–1), si la da.
  final double? confidence;

  Point<double> get center => Point(
      corners.map((p) => p.x).reduce((a, b) => a + b) / 4,
      corners.map((p) => p.y).reduce((a, b) => a + b) / 4);

  /// Dirección de lectura en radianes (0 = horizontal hacia la derecha).
  double get angle {
    final d = ((corners[1] - corners[0]) + (corners[2] - corners[3]));
    return atan2(d.y, d.x);
  }

  /// Largo del texto en su dirección de lectura.
  double get length =>
      (corners[0].distanceTo(corners[1]) + corners[3].distanceTo(corners[2])) /
      2;

  /// Alto del texto (perpendicular a la lectura).
  double get height =>
      (corners[0].distanceTo(corners[3]) + corners[1].distanceTo(corners[2])) /
      2;

  @override
  String toString() => 'OcrWord($text)';
}

/// Dónde está una fila en la foto y cuánto se fía el OCR de cada celda.
class FilaOcr {
  FilaOcr(this.caja, this.confianza);

  /// Rectángulo que envuelve las palabras de la fila (coordenadas de la foto).
  final Rectangle<double> caja;

  /// Confianza mínima de las palabras de cada celda (solo las que la traen).
  final Map<Campo, double> confianza;
}
