import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/export/pdf.dart';
import 'package:partidas/export/texto.dart';
import 'package:partidas/export/xlsx.dart';
import 'package:partidas/models/partida.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:xml/xml.dart';

import 'fixtures_data.dart';

Partida tablaGreey() {
  final j = greey();
  return Partida(
      cliente: 'Ana',
      partida: '3 Partiya',
      fecha: '11 dic',
      juegos: [j],
      conteos: {j.filas[0].id: 100});
}

pw.Font fuente(String peso) => pw.Font.ttf(
    File('assets/fonts/Geist-$peso.ttf').readAsBytesSync().buffer.asByteData());

String hoja1(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  final f = zip.findFile('xl/worksheets/sheet1.xml')!;
  return utf8.decode(f.content as List<int>);
}

void main() {
  test('texto de la tabla Greey', () {
    final t = textoTabla(tablaGreey());
    final lineas = t.split('\n');
    expect(lineas.first, '6 Greey · Partida 3 · 11 dic · Ana');
    expect(t, contains('1031 × 1100 — 100/116'));
    expect(t, contains('530 × 1172 — 0/38'));
    expect(lineas.last, startsWith('Listas 100 / 166 · Faltan 66 ('));
    expect(lineas.last, endsWith(' m²)'));
  });

  test('xlsx es un zip válido con las filas', () {
    final bytes = xlsxTabla(tablaGreey());
    final zip = ZipDecoder().decodeBytes(bytes);
    for (final n in [
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/workbook.xml',
      'xl/_rels/workbook.xml.rels',
      'xl/worksheets/sheet1.xml',
    ]) {
      expect(zip.findFile(n), isNotNull, reason: n);
      XmlDocument.parse(utf8.decode(zip.findFile(n)!.content as List<int>));
    }
    final doc = XmlDocument.parse(hoja1(bytes));
    final filas = doc.findAllElements('row').toList();
    expect(filas, hasLength(7));
    final celdas = filas[1].findElements('c').toList();
    final cantidad = celdas[4];
    expect(cantidad.getAttribute('t'), 'n');
    expect(cantidad.innerText, '116');
    expect(filas[0].innerText, contains('Producto'));
    expect(filas[1].innerText, contains('6 Greey'));
  });

  test('pdf empieza por %PDF', () async {
    final bytes = await pdfTabla(tablaGreey(),
        normal: fuente('Regular'), negrita: fuente('SemiBold'));
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
  });

  test('tabla vacía y sin nombre no falla', () async {
    final vacia = Partida.nueva();
    final sinFilas = Partida(
        cliente: '', partida: '', fecha: '', juegos: [Juego(nombre: '')]);
    for (final p in [vacia, sinFilas]) {
      expect(textoTabla(p), contains('Listas 0 / 0'));
      expect(hoja1(xlsxTabla(p)), contains('<row'));
      final pdf = await pdfTabla(p,
          normal: fuente('Regular'), negrita: fuente('SemiBold'));
      expect(ascii.decode(pdf.sublist(0, 4)), '%PDF');
      expect(nombreArchivo(p, 'xlsx'), 'tabla.xlsx');
    }
  });

  test('nombreArchivo solo usa letras, números, guiones', () {
    final p = tablaGreey()..juegos.first.nombre = '10 Oq/ñ';
    expect(nombreArchivo(p, 'pdf'), '10-Oq_P3_11-dic.pdf');
  });
}
