import '../logic/calc.dart';
import '../logic/etiquetas.dart';
import '../models/partida.dart';

/// Texto para WhatsApp o para copiar.
String textoTabla(Partida p) {
  final filas = p.juegos.isEmpty ? const <Fila>[] : p.juegos.first.filas;
  final s = statsPartida(p);
  final cabecera = [
    if (p.juegos.isNotEmpty && p.juegos.first.nombre.trim().isNotEmpty)
      p.juegos.first.nombre.trim(),
    subtituloTabla(p),
  ].where((e) => e.isNotEmpty).join(' · ');
  return [
    if (cabecera.isNotEmpty) cabecera,
    for (final f in filas)
      '${f.ancho} × ${f.alto} — ${hechasFila(f, p.conteos)}/${f.cantidad}',
    'Listas ${s.hechas} / ${s.total} · Faltan ${s.total - s.hechas} '
        '(${fmt2(s.m2Total - s.m2Hechos)} m²)',
  ].join('\n');
}

/// Nombre de archivo seguro: "10-Oq_P3_11-dic.xlsx" o "tabla.xlsx".
String nombreArchivo(Partida p, String ext) {
  String limpio(String s) => s
      .trim()
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  final producto = p.juegos.isEmpty ? '' : limpio(p.juegos.first.nombre);
  if (producto.isEmpty) return 'tabla.$ext';
  final n = limpio(numeroPartida(p));
  final partes = [
    producto,
    if (n.isNotEmpty) 'P$n',
    limpio(p.fecha),
  ].where((e) => e.isNotEmpty);
  return '${partes.join('_')}.$ext';
}
