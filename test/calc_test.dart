import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/logic/calc.dart';
import 'package:partidas/models/partida.dart';

import 'fixtures_data.dart';

void main() {
  test('m2Of usa ancho*alto/1e6*cantidad', () {
    expect(m2Of(1031, 1100, 116), closeTo(131.5556, 1e-9));
  });

  test('fmt2 usa coma decimal y 2 decimales', () {
    expect(fmt2(3.333), '3,33');
    expect(fmt2(161.364989), '161,36');
    expect(fmt2(0), '0,00');
  });

  test('6 Greey: 166 uds y 161,36 m2 totales', () {
    final s = statsJuego(greey(), {});
    expect(s.total, 166);
    expect(s.hechas, 0);
    expect(fmt2(s.m2Total), '161,36');
  });

  test('Partida 3: totales 46,50 (10 Oq) y 51,64 (6 Seriy)', () {
    expect(fmt2(statsJuego(oqP3(), {}).m2Total), '46,50');
    expect(fmt2(statsJuego(seriyP3(), {}).m2Total), '51,64');
  });

  test('statsJuego limita cada fila con min(hechas, total)', () {
    final j = greey();
    final s = statsJuego(j, {j.filas[2].id: 10, j.filas[4].id: 1});
    expect(s.hechas, 3 + 1);
    expect(s.m2Hechos, closeTo(m2Of(981, 641, 3) + m2Of(1100, 641, 1), 1e-9));
  });

  test('statsPartida da porcentaje sobre unidades', () {
    final j = greey();
    final p = Partida(
      id: 'p1',
      cliente: 'X',
      partida: '1 Partiya',
      fecha: '11 dic',
      juegos: [j],
      conteos: {j.filas[0].id: 83},
      creada: DateTime(2026, 12, 11),
    );
    final s = statsPartida(p);
    expect(s.hechas, 83);
    expect(s.total, 166);
    expect(s.porcentaje, closeTo(50, 1e-9));
  });

  test('statsPartida sin filas da 0 %', () {
    final p = Partida.nueva();
    expect(statsPartida(p).porcentaje, 0);
  });
}
