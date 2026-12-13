import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../logic/calc.dart';
import '../logic/etiquetas.dart';
import '../models/partida.dart';
import 'xlsx.dart' show cabeceraColumnas;

const _gris = PdfColor.fromInt(0xFF6B6B67);
const _linea = PdfColor.fromInt(0xFFE3E3DF);
const _superficie = PdfColor.fromInt(0xFFF2F2EF);
const _menta = PdfColor.fromInt(0xFF19D3A2);

/// PDF A4 de una tabla: título, datos, filas y total.
Future<Uint8List> pdfTabla(Partida p,
    {required pw.Font normal, required pw.Font negrita}) {
  final filas = p.juegos.isEmpty ? const <Fila>[] : p.juegos.first.filas;
  final s = statsPartida(p);
  final partida = numeroPartida(p);
  final producto = p.juegos.isEmpty ? '' : p.juegos.first.nombre.trim();
  final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: normal, bold: negrita));
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (_) => [
      pw.Text(nombreProducto(p),
          style: pw.TextStyle(font: negrita, fontSize: 24)),
      pw.SizedBox(height: 4),
      pw.Text(subtituloTabla(p),
          style: const pw.TextStyle(color: _gris, fontSize: 12)),
      pw.SizedBox(height: 18),
      pw.Text('Listas ${s.hechas} / ${s.total}',
          style: pw.TextStyle(font: negrita, fontSize: 16)),
      pw.SizedBox(height: 6),
      pw.LinearProgressIndicator(
          value: s.total == 0 ? 0 : s.hechas / s.total,
          valueColor: _menta,
          backgroundColor: _linea,
          minHeight: 4),
      pw.SizedBox(height: 18),
      pw.TableHelper.fromTextArray(
        headers: cabeceraColumnas,
        data: [
          for (final f in filas)
            [
              partida,
              producto,
              '${f.ancho}',
              '${f.alto}',
              '${f.cantidad}',
              '${hechasFila(f, p.conteos)}',
              '${f.cantidad - hechasFila(f, p.conteos)}',
              fmt2(f.m2),
            ]
        ],
        headerStyle: pw.TextStyle(font: negrita, fontSize: 10),
        cellStyle: const pw.TextStyle(fontSize: 10),
        headerDecoration: const pw.BoxDecoration(color: _superficie),
        border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _linea, width: 0.5),
            bottom: pw.BorderSide(color: _linea, width: 0.5)),
        cellAlignments: {for (var i = 2; i < 8; i++) i: pw.Alignment.centerRight},
      ),
      pw.SizedBox(height: 14),
      pw.Text(
          'Faltan ${s.total - s.hechas} · '
          '${fmt2(s.m2Total - s.m2Hechos)} m² de ${fmt2(s.m2Total)} m²',
          style: const pw.TextStyle(color: _gris, fontSize: 11)),
    ],
  ));
  return doc.save();
}
