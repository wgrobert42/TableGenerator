import '../models/partida.dart';

/// Número de partida ("3 Partiya" → "3"); el texto tal cual si no empieza
/// por un número.
String numeroPartida(Partida p) {
  final t = p.partida.trim();
  final m = RegExp(r'^\d+').firstMatch(t);
  return m != null ? m[0]! : t;
}

/// Producto de la tabla ("10 Oq"), o "Sin nombre".
String nombreProducto(Partida p) {
  final n = p.juegos.isEmpty ? '' : p.juegos.first.nombre.trim();
  return n.isEmpty ? 'Sin nombre' : n;
}

/// "Partida 3 · 11 dic · Ana", sin partes vacías.
String subtituloTabla(Partida p) {
  final n = numeroPartida(p);
  return [
    if (n.isNotEmpty) 'Partida $n',
    p.fecha.trim(),
    p.cliente.trim(),
  ].where((s) => s.isNotEmpty).join(' · ');
}
