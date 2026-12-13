import 'dart:math';

import 'package:partidas/logic/calc.dart';
import 'package:partidas/ocr/ocr_types.dart';

/// Palabra horizontal con caja (izq, arriba, der, abajo).
OcrWord w(String text, double l, double t, double r, double b,
        {double? conf}) =>
    OcrWord.box(text, l, t, r, b, confidence: conf);

/// Palabra escrita de abajo hacia arriba (girada 90° a la izquierda).
OcrWord vertical(String text, double l, double t, double r, double b) =>
    OcrWord(text, [
      Point(l, b), // inicio del texto, lado superior
      Point(l, t),
      Point(r, t),
      Point(r, b),
    ]);

/// Gira todas las esquinas [grados] alrededor del origen (como una foto girada).
List<OcrWord> rotar(List<OcrWord> ws, double grados) {
  final a = grados * pi / 180;
  final c = cos(a), s = sin(a);
  return [
    for (final x in ws)
      OcrWord(x.text, [
        for (final p in x.corners) Point(p.x * c - p.y * s, p.x * s + p.y * c)
      ])
  ];
}

/// Inclina cada palabra un poco alrededor de su centro y desplaza su altura
/// según su posición horizontal (perspectiva leve de una foto de móvil).
List<OcrWord> inclinar(List<OcrWord> ws, double grados) {
  final a = grados * pi / 180;
  final c = cos(a), s = sin(a);
  return [
    for (final x in ws)
      () {
        final cx = x.corners.map((p) => p.x).reduce((a, b) => a + b) / 4;
        final cy = x.corners.map((p) => p.y).reduce((a, b) => a + b) / 4;
        final dy = cx * tan(a);
        return OcrWord(x.text, [
          for (final p in x.corners)
            Point(cx + (p.x - cx) * c - (p.y - cy) * s,
                cy + dy + (p.x - cx) * s + (p.y - cy) * c)
        ]);
      }()
  ];
}

/// Lo que el OCR del móvil devolvería para la foto de ejemplo "6 Greey"
/// (coordenadas medidas sobre la foto, ~2000 x 1480 px).
List<OcrWord> greeyWords() => [
      w('6', 468, 200, 515, 262),
      w('Greey', 543, 205, 792, 285),
      w('Razmer', 478, 315, 740, 378),
      w('Soni', 943, 330, 1085, 390),
      w('11.geK', 1165, 350, 1283, 385),
      w('1031', 340, 415, 475, 462),
      w('x', 575, 430, 605, 462),
      w('1100', 720, 425, 855, 472),
      w('116', 965, 430, 1060, 478),
      w('131,56', 1172, 443, 1287, 476),
      w('530', 355, 500, 457, 547),
      w('x', 573, 515, 603, 547),
      w('1172', 718, 508, 850, 556),
      w('38', 980, 513, 1043, 560),
      w('23,60', 1190, 526, 1285, 558),
      w('981', 350, 585, 453, 632),
      w('x', 570, 600, 598, 632),
      w('641', 733, 592, 830, 640),
      w('3', 990, 600, 1022, 643),
      w('1,89', 1210, 610, 1282, 641),
      w('681', 348, 670, 450, 717),
      w('x', 568, 686, 596, 717),
      w('641', 730, 676, 828, 723),
      w('6', 990, 683, 1020, 727),
      w('2,62', 1207, 692, 1280, 724),
      w('1100', 330, 757, 465, 803),
      w('x', 565, 770, 593, 803),
      w('641', 727, 760, 825, 808),
      w('1', 990, 767, 1015, 810),
      w('0,71', 1205, 776, 1279, 807),
      w('454', 340, 843, 443, 888),
      w('x', 563, 857, 590, 888),
      w('1095', 707, 845, 838, 893),
      w('2', 985, 850, 1015, 893),
      w('0,99', 1203, 858, 1278, 890),
      w('161,36', 1158, 930, 1275, 962),
      vertical('1', 135, 685, 182, 712),
      vertical('Partiya', 135, 470, 190, 680),
      vertical('20-list', 222, 510, 272, 680),
      // Ruido del borde inferior de la foto.
      w('nies', 5, 1450, 60, 1470),
      w('Fane', 260, 1452, 300, 1474),
    ];

String dec(double v) => fmt2(v);

/// Construye las palabras de una hoja con uno o varios juegos lado a lado.
/// Cada juego: nombre y filas [ancho, alto, cantidad].
List<OcrWord> hoja({
  required List<(String, List<List<int>>)> juegos,
  double separacion = 1300,
  double totalM2Override = -1,
  bool conM2 = true,
}) {
  final ws = <OcrWord>[];
  for (var t = 0; t < juegos.length; t++) {
    final (nombre, filas) = juegos[t];
    final x0 = 300 + t * separacion;
    final partes = nombre.split(' ');
    ws.add(w(partes[0], x0 + 200, 100, x0 + 260, 160));
    ws.add(w(partes[1], x0 + 280, 100, x0 + 420, 160));
    ws.add(w('Razmer', x0 + 120, 210, x0 + 380, 270));
    ws.add(w('Soni', x0 + 600, 210, x0 + 720, 270));
    var y = 300.0;
    var total = 0.0;
    for (final f in filas) {
      ws.add(w('${f[0]}', x0, y, x0 + 130, y + 46));
      ws.add(w('x', x0 + 230, y + 14, x0 + 258, y + 46));
      ws.add(w('${f[1]}', x0 + 380, y, x0 + 510, y + 46));
      ws.add(w('${f[2]}', x0 + 640, y, x0 + 640 + 30.0 * '${f[2]}'.length,
          y + 46));
      final m2 = m2Of(f[0], f[1], f[2]);
      total += m2;
      if (conM2) ws.add(w(dec(m2), x0 + 880, y + 12, x0 + 980, y + 44));
      y += 84;
    }
    if (conM2 || totalM2Override >= 0) {
      ws.add(w(dec(totalM2Override >= 0 ? totalM2Override : total), x0 + 860,
          y + 20, x0 + 980, y + 54));
    }
  }
  return ws;
}
