import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/logic/edicion.dart';
import 'package:partidas/models/partida.dart';

import 'fixtures_data.dart';

Partida tabla() {
  final j = greey();
  return Partida(
      cliente: '',
      partida: '',
      fecha: '',
      juegos: [j],
      conteos: {j.filas[0].id: 5, j.filas[1].id: 3});
}

void main() {
  test('quitar y reponer una fila la deja en su sitio con su conteo', () {
    final p = tabla();
    final f1 = p.juegos.first.filas[1];
    final q = quitarFila(p, f1.id)!;
    expect(q.indice, 1);
    expect(q.conteo, 3);
    expect(p.juegos.first.filas.map((f) => f.id), isNot(contains(f1.id)));
    expect(p.conteos.containsKey(f1.id), isFalse);
    reponerFila(p, q);
    expect(p.juegos.first.filas[1].id, f1.id);
    expect(p.conteos[f1.id], 3);
  });

  test('reponer conserva cambios hechos después en otras filas', () {
    final p = tabla();
    final f0 = p.juegos.first.filas[0], f1 = p.juegos.first.filas[1];
    final q = quitarFila(p, f1.id)!;
    p.conteos[f0.id] = 9;
    reponerFila(p, q);
    expect(p.conteos[f0.id], 9);
    expect(p.conteos[f1.id], 3);
    expect(p.juegos.first.filas, hasLength(6));
  });

  test('quitar una fila que no existe devuelve null', () {
    final p = tabla();
    expect(quitarFila(p, 'nada'), isNull);
    expect(p.juegos.first.filas, hasLength(6));
  });
}
