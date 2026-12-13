import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/data/separar.dart';
import 'package:partidas/models/partida.dart';

import 'fixtures_data.dart';

Partida doble() {
  final a = oqP3(), b = seriyP3();
  return Partida(
    id: 'p1',
    cliente: 'Ana',
    partida: '3 Partiya',
    fecha: '11 dic',
    juegos: [a, b],
    conteos: {a.filas[0].id: 2, b.filas[1].id: 1},
    creada: DateTime(2026, 12, 11, 10),
  );
}

void main() {
  test('una partida con 2 juegos se convierte en 2 tablas', () {
    final r = separarJuegos([doble()]);
    expect(r, hasLength(2));
    expect(r[0].id, 'p1');
    expect(r[1].id, 'p1~${seriyP3().id}');
    for (final t in r) {
      expect(t.juegos, hasLength(1));
      expect(t.cliente, 'Ana');
      expect(t.partida, '3 Partiya');
      expect(t.fecha, '11 dic');
    }
    expect(r[0].juegos.single.nombre, '10 Oq');
    expect(r[1].juegos.single.nombre, '6 Seriy');
    // La primera sigue siendo la más reciente al ordenar.
    expect(r[0].creada.isAfter(r[1].creada), isTrue);
    expect(r[0].creada, DateTime(2026, 12, 11, 10));
  });

  test('los conteos se reparten por fila', () {
    final r = separarJuegos([doble()]);
    expect(r[0].conteos, {oqP3().filas[0].id: 2});
    expect(r[1].conteos, {seriyP3().filas[1].id: 1});
  });

  test('separar dos veces da lo mismo', () {
    final una = separarJuegos([doble()]);
    final dos = separarJuegos(una);
    expect([for (final p in dos) p.toJson()], [for (final p in una) p.toJson()]);
  });

  test('partidas con 0 o 1 juego no cambian', () {
    final sola = Partida(
        id: 'x', cliente: '', partida: '', fecha: '', juegos: [greey()]);
    final vacia = Partida.nueva();
    final r = separarJuegos([sola, vacia]);
    expect(identical(r[0], sola), isTrue);
    expect(identical(r[1], vacia), isTrue);
  });
}
