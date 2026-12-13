import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../logic/calc.dart';
import '../logic/etiquetas.dart';
import '../models/partida.dart';

const cabeceraColumnas = [
  'Partida', 'Producto', 'Ancho', 'Alto', 'Cantidad', 'Listas', 'Faltan', 'm²',
];

/// Libro de Excel (.xlsx) con una hoja "Tabla": cabecera y una fila por
/// medida. Escrito a mano (SpreadsheetML mínimo) para no depender de nada.
Uint8List xlsxTabla(Partida p) {
  final filas = p.juegos.isEmpty ? const <Fila>[] : p.juegos.first.filas;
  final partida = numeroPartida(p);
  final producto = p.juegos.isEmpty ? '' : p.juegos.first.nombre.trim();
  final rows = StringBuffer()
    ..write(_fila(1, [for (final c in cabeceraColumnas) c]));
  for (var i = 0; i < filas.length; i++) {
    final f = filas[i];
    final h = hechasFila(f, p.conteos);
    rows.write(_fila(i + 2, [
      partida,
      producto,
      f.ancho,
      f.alto,
      f.cantidad,
      h,
      f.cantidad - h,
      double.parse(f.m2.toStringAsFixed(2)),
    ]));
  }
  final archivos = {
    '[Content_Types].xml': _contentTypes,
    '_rels/.rels': _rels,
    'xl/workbook.xml': _workbook,
    'xl/_rels/workbook.xml.rels': _workbookRels,
    'xl/worksheets/sheet1.xml': '$_xml<worksheet xmlns="$_ns">'
        '<sheetData>$rows</sheetData></worksheet>',
  };
  final zip = Archive();
  archivos.forEach((n, c) => zip.addFile(ArchiveFile.bytes(n, utf8.encode(c))));
  return Uint8List.fromList(ZipEncoder().encode(zip));
}

String _fila(int r, List<Object> valores) {
  final b = StringBuffer('<row r="$r">');
  for (var c = 0; c < valores.length; c++) {
    final ref = '${String.fromCharCode(65 + c)}$r';
    final v = valores[c];
    if (v is num) {
      b.write('<c r="$ref" t="n"><v>$v</v></c>');
    } else {
      b.write('<c r="$ref" t="inlineStr"><is><t>${_esc('$v')}</t></is></c>');
    }
  }
  return '$b</row>';
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

const _xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
const _ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _contentTypes = '$_xml'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '</Types>';
const _rels = '$_xml'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="$_rel/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>';
const _workbook = '$_xml'
    '<workbook xmlns="$_ns" xmlns:r="$_rel">'
    '<sheets><sheet name="Tabla" sheetId="1" r:id="rId1"/></sheets>'
    '</workbook>';
const _workbookRels = '$_xml'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="$_rel/worksheet" Target="worksheets/sheet1.xml"/>'
    '</Relationships>';
