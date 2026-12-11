import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/models/partida.dart';

import 'fixtures_data.dart';

void main() {
  test('Partida sobrevive ida y vuelta por JSON', () {
    final j = greey();
    final p = Partida(
      id: 'p1',
      cliente: 'Azizhon Tripleks',
      partida: '1 Partiya 20-list',
      fecha: '11 dic',
      juegos: [j],
      conteos: {j.filas[1].id: 5},
      creada: DateTime(2026, 12, 11, 9, 30),
    );
    final back = Partida.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), p.toJson());
    expect(back.juegos.first.filas.first.m2Impreso, 131.56);
    expect(back.juegos.first.totalImpreso, 161.36);
    expect(back.conteos[j.filas[1].id], 5);
  });

  test('copy es profunda', () {
    final p = Partida.nueva()..juegos.add(greey());
    final c = p.copy();
    c.juegos.first.filas.first.cantidad = 1;
    expect(p.juegos.first.filas.first.cantidad, 116);
  });

  test('newId no se repite', () {
    final ids = {for (var i = 0; i < 1000; i++) newId()};
    expect(ids.length, 1000);
  });
}
