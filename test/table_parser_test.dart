import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/logic/campo.dart';
import 'package:partidas/logic/verify.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ocr/fecha.dart';
import 'package:partidas/ocr/ocr_types.dart';
import 'package:partidas/ocr/table_parser.dart';

import 'ocr_helpers.dart';

List<List<num>> filas(Juego j) => [
      for (final f in j.filas) [f.ancho, f.alto, f.cantidad]
    ];

const greeyEsperado = [
  [1031, 1100, 116],
  [530, 1172, 38],
  [981, 641, 3],
  [681, 641, 6],
  [1100, 641, 1],
  [454, 1095, 2],
];

const oqP3 = [
  [1125, 1480, 2],
  [1135, 1480, 2],
  [1175, 1480, 8],
  [1215, 1480, 2],
  [1210, 1480, 2],
  [725, 3130, 4],
  [770, 3130, 4],
];

const seriyP3 = [
  [1125, 1700, 2],
  [1135, 1700, 2],
  [1175, 1700, 8],
  [1215, 1700, 2],
  [1210, 1700, 2],
  [725, 3300, 4],
  [770, 3300, 4],
];

void main() {
  group('parseFecha', () {
    test('mes ruso leído con letras latinas', () {
      expect(parseFecha('11.geK'), '11 dic');
      expect(parseFecha('11.4ek'), '11 dic');
      expect(parseFecha('20.HOA'), '20 nov');
      expect(parseFecha('23.ноя'), '23 nov');
      expect(parseFecha('27.Hos'), '27 nov');
    });
    test('no es fecha', () {
      expect(parseFecha('131,56'), isNull);
      expect(parseFecha('Greey'), isNull);
      expect(parseFecha('20-list'), isNull);
    });
  });

  group('6 Greey (foto de ejemplo)', () {
    void comprobar(ParsedSheet s) {
      expect(s.juegos, hasLength(1));
      final j = s.juegos.single;
      expect(j.nombre, '6 Greey');
      expect(filas(j), greeyEsperado);
      expect(j.filas.map((f) => f.m2Impreso),
          [131.56, 23.60, 1.89, 2.62, 0.71, 0.99]);
      expect(j.totalImpreso, 161.36);
      expect(verificar(s.juegos).todoVerificado, isTrue);
      expect(s.partida, '1 Partiya 20-list');
      expect(s.fecha, '11 dic');
    }

    test('lectura derecha', () => comprobar(parseSheet(greeyWords())));

    test('foto algo inclinada', () {
      comprobar(parseSheet(inclinar(greeyWords(), 2.5)));
    });

    test('foto girada 90°', () {
      comprobar(parseSheet(rotar(greeyWords(), 90)));
    });

    test('foto girada -90°', () {
      comprobar(parseSheet(rotar(greeyWords(), -90)));
    });
  });

  test('dos juegos lado a lado (Partida 3) con totales', () {
    final s = parseSheet(hoja(juegos: [('10 Oq', oqP3), ('6 Seriy', seriyP3)]));
    expect(s.juegos.map((j) => j.nombre), ['10 Oq', '6 Seriy']);
    expect(filas(s.juegos[0]), oqP3);
    expect(filas(s.juegos[1]), seriyP3);
    expect(s.juegos[0].totalImpreso, 46.50);
    expect(s.juegos[1].totalImpreso, 51.64);
    expect(verificar(s.juegos).todoVerificado, isTrue);
  });

  test('juego derecho con menos filas', () {
    final s = parseSheet(hoja(juegos: [
      ('10 Oq', oqP3),
      ('6 Seriy', [
        [1175, 1700, 30],
        [725, 3300, 10],
      ]),
    ]));
    expect(filas(s.juegos[0]), oqP3);
    expect(filas(s.juegos[1]), [
      [1175, 1700, 30],
      [725, 3300, 10],
    ]);
    expect(s.juegos[1].totalImpreso, 83.85);
  });

  test('ignora número suelto, fila vacía con solo x, y marcas de bolígrafo', () {
    final ws = hoja(juegos: [('10 Oq', oqP3)])
      // Etiqueta vertical y un 7 suelto debajo, a la altura de una fila.
      ..add(vertical('3', 120, 640, 170, 668))
      ..add(vertical('Partiya', 120, 420, 175, 630))
      ..add(w('7', 140, 552, 165, 596))
      // Fila vacía: solo la x.
      ..add(w('x', 530, 300 + 84 * 7 + 14, 558, 300 + 84 * 7 + 46))
      // Marca de bolígrafo junto a una medida y pegada a una cantidad.
      ..add(w('//', 440, 384, 470, 430));
    final i = ws.indexWhere((x) => x.text == '8');
    ws[i] = OcrWord('8//', ws[i].corners);
    final s = parseSheet(ws);
    expect(s.juegos, hasLength(1));
    expect(filas(s.juegos.single), oqP3);
    expect(s.partida, '3 Partiya');
  });

  test('trazo de bolígrafo leído como número entre columnas se ignora', () {
    final ws = hoja(juegos: [('10 Oq', oqP3)])
      // «//» leído como «11» entre la columna de alto y la de cantidad.
      ..add(w('11', 300 + 560, 300 + 84 * 2, 300 + 590, 300 + 84 * 2 + 46));
    final s = parseSheet(ws);
    expect(filas(s.juegos.single), oqP3);
    expect(verificar(s.juegos).todoVerificado, isTrue);
  });

  test('decimal partido en dos palabras o con punto', () {
    final ws = hoja(juegos: [('10 Oq', oqP3)]);
    final i = ws.indexWhere((x) => x.text == '3,33');
    final c = ws[i].corners;
    ws[i] = w('3,', c[0].x, c[0].y, c[0].x + 40, c[2].y);
    ws.add(w('33', c[0].x + 52, c[0].y, c[1].x, c[2].y));
    final k = ws.indexWhere((x) => x.text == '3,36');
    ws[k] = OcrWord('3.36', ws[k].corners);
    final s = parseSheet(ws);
    expect(s.juegos.single.filas[0].m2Impreso, 3.33);
    expect(s.juegos.single.filas[1].m2Impreso, 3.36);
    expect(verificar(s.juegos).mal, 0);
  });

  test('coma perdida en el m² (13156) se interpreta como 131,56', () {
    final ws = greeyWords();
    final i = ws.indexWhere((x) => x.text == '131,56');
    ws[i] = OcrWord('13156', ws[i].corners);
    final s = parseSheet(ws);
    expect(filas(s.juegos.single), greeyEsperado);
    expect(s.juegos.single.filas[0].m2Impreso, 131.56);
  });

  test('cantidad mal leída queda marcada, no pasa en silencio', () {
    final ws = greeyWords();
    final i = ws.indexWhere((x) => x.text == '116');
    ws[i] = OcrWord('16', ws[i].corners);
    final s = parseSheet(ws);
    final r = verificar(s.juegos);
    expect(r.mal, 1);
    expect(sugerencia(s.juegos.single.filas[0])!.cantidad, 116);
  });

  test('cantidad no leída: la fila aparece con cantidad 0 para corregir', () {
    final ws = greeyWords()..removeWhere((x) => x.text == '38');
    final s = parseSheet(ws);
    final f = s.juegos.single.filas[1];
    expect([f.ancho, f.alto, f.cantidad], [530, 1172, 0]);
    expect(estadoFila(f), FilaEstado.mal);
    expect(sugerencia(f)!.cantidad, 38);
  });

  test('hoja sin columna de m²', () {
    final s = parseSheet(hoja(juegos: [('10 Oq', oqP3)], conM2: false));
    expect(filas(s.juegos.single), oqP3);
    expect(s.juegos.single.filas.every((f) => f.m2Impreso == null), isTrue);
    expect(s.juegos.single.totalImpreso, isNull);
  });

  test('hoja sin m²: fila sin cantidad leída aparece con cantidad 0', () {
    final ws = hoja(juegos: [('10 Oq', oqP3)], conM2: false);
    final i = ws.indexWhere((x) => x.text == '8');
    ws.removeAt(i);
    final s = parseSheet(ws);
    final f = s.juegos.single.filas;
    expect(f, hasLength(7));
    expect([f[2].ancho, f[2].alto, f[2].cantidad], [1175, 1480, 0]);
  });

  test('sin nada legible devuelve hoja vacía', () {
    final s = parseSheet([w('hola', 0, 0, 100, 40)]);
    expect(s.juegos, isEmpty);
    expect(s.score, 0);
  });

  test('la puntuación prefiere la lectura correcta', () {
    final buena = parseSheet(greeyWords());
    final ws = greeyWords();
    for (final t in ['116', '38', '3']) {
      final i = ws.indexWhere((x) => x.text == t);
      ws[i] = OcrWord('9', ws[i].corners);
    }
    expect(buena.score, greaterThan(parseSheet(ws).score));
  });

  test('cada fila leída trae su caja en la foto', () {
    final ws = greeyWords();
    final h = parseSheet(ws);
    final f = h.juegos.single.filas.firstWhere((f) => f.ancho == 1031);
    final caja = h.ocr[f.id]!.caja;
    Point<double> centro(String t, double y) =>
        ws.firstWhere((w) => w.text == t && (w.center.y - y).abs() < 40).center;
    for (final t in ['1031', '1100', '116', '131,56']) {
      expect(caja.containsPoint(centro(t, 450)), isTrue, reason: t);
    }
    expect(caja.containsPoint(centro('530', 523)), isFalse);
    expect(h.ocr.length, 6);
  });

  test('la confianza de la celda es la de su palabra', () {
    final ws = hoja(juegos: [
      ('6 Greey', [
        [1031, 1100, 116],
        [530, 1172, 38],
      ])
    ]);
    final i = ws.indexWhere((x) => x.text == '116');
    final q = ws[i];
    ws[i] = OcrWord(q.text, q.corners, confidence: 0.4);
    final h = parseSheet(ws);
    final f0 = h.juegos.single.filas[0], f1 = h.juegos.single.filas[1];
    expect(h.ocr[f0.id]!.confianza[Campo.cantidad], 0.4);
    expect(h.ocr[f0.id]!.confianza.containsKey(Campo.ancho), isFalse);
    expect(h.ocr[f1.id]!.confianza, isEmpty);
  });
}
