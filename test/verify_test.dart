import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/logic/verify.dart';
import 'package:partidas/models/partida.dart';

import 'fixtures_data.dart';

void main() {
  test('todas las filas de 6 Greey cuadran con su m2 impreso', () {
    for (final f in greey().filas) {
      expect(estadoFila(f), FilaEstado.ok, reason: '${f.ancho}x${f.alto}');
    }
  });

  test('fila sin m2 impreso queda sinDato y sin sugerencia', () {
    final f = Fila(ancho: 1125, alto: 1480, cantidad: 2);
    expect(estadoFila(f), FilaEstado.sinDato);
    expect(sugerencia(f), isNull);
  });

  test('cantidad mal leída (16) se marca mal y se sugiere 116 desde el m2', () {
    final f = Fila(ancho: 1031, alto: 1100, cantidad: 16, m2Impreso: 131.56);
    expect(estadoFila(f), FilaEstado.mal);
    final s = sugerencia(f)!;
    expect([s.ancho, s.alto, s.cantidad], [1031, 1100, 116]);
    expect(s.id, f.id);
  });

  test('un dígito mal leído en el ancho (1036) sugiere 1031', () {
    final f = Fila(ancho: 1036, alto: 1100, cantidad: 116, m2Impreso: 131.56);
    expect(estadoFila(f), FilaEstado.mal);
    final s = sugerencia(f)!;
    expect([s.ancho, s.alto, s.cantidad], [1031, 1100, 116]);
  });

  test('cantidad 3 leída como 8 se detecta y corrige', () {
    final f = Fila(ancho: 981, alto: 641, cantidad: 8, m2Impreso: 1.89);
    expect(estadoFila(f), FilaEstado.mal);
    expect(sugerencia(f)!.cantidad, 3);
  });

  test('sin sugerencia cuando nada cuadra', () {
    final f = Fila(ancho: 100, alto: 100, cantidad: 1, m2Impreso: 77.77);
    expect(sugerencia(f), isNull);
  });

  test('totalCuadra: ok, falta una fila, o sin total impreso', () {
    expect(totalCuadra(greey()), isTrue);
    final falta = greey()..filas.removeLast();
    expect(totalCuadra(falta), isFalse);
    expect(totalCuadra(Juego(nombre: 'x', filas: greey().filas)), isNull);
  });

  test('verificar resume filas y totales', () {
    final g = greey();
    g.filas[0].cantidad = 16;
    final r = verificar([g, oqP3()]);
    expect(r.ok, 5);
    expect(r.mal, 1);
    expect(r.sinDato, 7);
    expect(r.totalesMal, ['6 Greey']);
    expect(r.todoVerificado, isFalse);
    expect(verificar([greey()]).todoVerificado, isTrue);
  });
}
