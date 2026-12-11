import 'dart:math';

/// Una palabra leída por el OCR con sus 4 esquinas en orden de lectura:
/// arriba-izquierda, arriba-derecha, abajo-derecha, abajo-izquierda
/// (respecto al propio texto, aunque esté girado en la foto).
class OcrWord {
  OcrWord(this.text, this.corners) : assert(corners.length == 4);

  factory OcrWord.box(String text, double l, double t, double r, double b) =>
      OcrWord(text, [Point(l, t), Point(r, t), Point(r, b), Point(l, b)]);

  final String text;
  final List<Point<double>> corners;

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
