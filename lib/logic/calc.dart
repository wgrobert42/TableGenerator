import 'dart:math';

import '../models/partida.dart';

/// m² de una fila: ancho * alto (mm) / 1.000.000 * cantidad.
double m2Of(int ancho, int alto, int cantidad) => ancho * alto * cantidad / 1e6;

/// Número con 2 decimales y coma decimal: 3.333 -> "3,33".
String fmt2(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

class JuegoStats {
  const JuegoStats(this.hechas, this.total, this.m2Hechos, this.m2Total);
  final int hechas;
  final int total;
  final double m2Hechos;
  final double m2Total;
}

class PartidaStats extends JuegoStats {
  const PartidaStats(super.hechas, super.total, super.m2Hechos, super.m2Total);
  double get porcentaje => total == 0 ? 0 : hechas / total * 100;
}

/// Hechas de una fila, sin pasar de lo necesario.
int hechasFila(Fila f, Map<String, int> conteos) =>
    min(conteos[f.id] ?? 0, f.cantidad);

JuegoStats statsJuego(Juego j, Map<String, int> conteos) {
  var hechas = 0, total = 0;
  var m2h = 0.0, m2t = 0.0;
  for (final f in j.filas) {
    final h = hechasFila(f, conteos);
    hechas += h;
    total += f.cantidad;
    m2h += m2Of(f.ancho, f.alto, h);
    m2t += f.m2;
  }
  return JuegoStats(hechas, total, m2h, m2t);
}

PartidaStats statsPartida(Partida p) {
  var hechas = 0, total = 0;
  var m2h = 0.0, m2t = 0.0;
  for (final j in p.juegos) {
    final s = statsJuego(j, p.conteos);
    hechas += s.hechas;
    total += s.total;
    m2h += s.m2Hechos;
    m2t += s.m2Total;
  }
  return PartidaStats(hechas, total, m2h, m2t);
}
