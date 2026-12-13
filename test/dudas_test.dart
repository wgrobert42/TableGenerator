import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/logic/campo.dart';
import 'package:partidas/logic/dudas.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ocr/ocr_types.dart';

import 'fixtures_data.dart';

Fila fila(int a, int h, int q, [double? m2]) =>
    Fila(ancho: a, alto: h, cantidad: q, m2Impreso: m2);

FilaOcr conf(Map<Campo, double> c) =>
    FilaOcr(const Rectangle(0, 0, 10, 10), c);

void comprobarOpciones(Fila f, Map<Campo, Duda> d) {
  for (final duda in d.values) {
    final leido = switch (duda.campo) {
      Campo.ancho => f.ancho,
      Campo.alto => f.alto,
      Campo.cantidad => f.cantidad,
      Campo.m2 => f.m2Impreso,
    };
    expect(duda.opciones, isNot(contains(leido)));
    expect(duda.opciones.every((o) => o > 0), isTrue);
    expect(duda.opciones.length, lessThanOrEqualTo(3));
  }
}

void main() {
  test('fila que cuadra no tiene dudas', () {
    expect(dudasFila(fila(1031, 1100, 116, 131.56)), isEmpty);
  });

  test('cantidad mal leída: la cantidad es dudosa y la buena está la primera',
      () {
    final f = fila(1031, 1100, 176, 131.56);
    final d = dudasFila(f);
    expect(d.keys, [Campo.cantidad]);
    expect(d[Campo.cantidad]!.opciones.first, 116);
    expect(d[Campo.cantidad]!.cuadra, isTrue);
    comprobarOpciones(f, d);
  });

  test('medida mal leída: 1031 leído como 7031', () {
    final f = fila(7031, 1100, 116, 131.56);
    final d = dudasFila(f);
    expect(d.keys, [Campo.ancho]);
    expect(d[Campo.ancho]!.opciones, [1031]);
    comprobarOpciones(f, d);
  });

  test('nada cuadra: ancho, alto, cantidad y m² dudosos', () {
    final f = fila(1031, 1100, 116, 99.99);
    final d = dudasFila(f);
    expect(d.keys.toSet(),
        {Campo.ancho, Campo.alto, Campo.cantidad, Campo.m2});
    expect(d[Campo.m2]!.opciones, [131.56]);
    expect(d.values.every((x) => !x.cuadra), isTrue);
    comprobarOpciones(f, d);
  });

  test('sin m² y confianza baja: dudosa con opciones de confusión', () {
    final f = fila(981, 647, 3);
    final hermanas = [fila(681, 641, 6), fila(1100, 641, 1), f];
    final d = dudasFila(f,
        ocr: conf({Campo.alto: 0.5, Campo.ancho: 0.95}), hermanas: hermanas);
    expect(d.keys, [Campo.alto]);
    expect(d[Campo.alto]!.opciones.first, 641);
    expect(d[Campo.alto]!.cuadra, isFalse);
    comprobarOpciones(f, d);
  });

  test('sin m² y confianza alta (o sin dato): sin dudas', () {
    final f = fila(981, 647, 3);
    expect(dudasFila(f, ocr: conf({Campo.alto: 0.95})), isEmpty);
    expect(dudasFila(f), isEmpty);
  });

  test('con m² que cuadran la confianza baja no importa', () {
    final f = fila(1031, 1100, 116, 131.56);
    expect(dudasFila(f, ocr: conf({Campo.cantidad: 0.1})), isEmpty);
  });

  test('total que no cuadra ofrece la suma', () {
    final j = greey()..totalImpreso = 150.00;
    expect(opcionesTotal(j), [161.36]);
    expect(opcionesTotal(greey()), isNull);
    expect(opcionesTotal(oqP3()..totalImpreso = null), isNull);
  });

  test('una fila mal leída no hace dudoso el total si los m² impresos lo suman',
      () {
    final j = greey();
    j.filas[0].cantidad = 176;
    expect(opcionesTotal(j), isNull);
    expect(contarDudas([j], const {}), 1);
  });

  test('contarDudas suma celdas dudosas y totales que no cuadran', () {
    final j = greey()..totalImpreso = 150.00;
    j.filas[0].cantidad = 176;
    expect(contarDudas([j], const {}), 2);
    expect(contarDudas([greey()], const {}), 0);
  });
}
