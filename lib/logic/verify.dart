import '../models/partida.dart';
import 'calc.dart';

/// Tolerancia de m² entre lo calculado y lo impreso.
const double tolM2 = 0.02;

enum FilaEstado { ok, mal, sinDato }

bool _cuadra(double calculado, double impreso) =>
    (calculado - impreso).abs() <= tolM2 + 1e-9;

FilaEstado estadoFila(Fila f) {
  final imp = f.m2Impreso;
  if (imp == null) return FilaEstado.sinDato;
  return _cuadra(f.m2, imp) ? FilaEstado.ok : FilaEstado.mal;
}

/// null si el juego no tiene total impreso.
bool? totalCuadra(Juego j) {
  final t = j.totalImpreso;
  if (t == null) return null;
  final suma = j.filas.fold<double>(0, (a, f) => a + f.m2);
  return _cuadra(suma, t);
}

/// Propone una corrección para una fila que no cuadra con su m² impreso:
/// 1) la cantidad deducida del m² impreso (si se parece a la leída: un
/// dígito cambiado, de más o de menos); 2) si no, el único cambio de un
/// dígito (en ancho, alto o cantidad) que haga cuadrar la fila.
/// Devuelve null si no hay una corrección clara.
Fila? sugerencia(Fila f) {
  if (estadoFila(f) != FilaEstado.mal) return null;
  final imp = f.m2Impreso!;
  final area = f.ancho * f.alto / 1e6;
  if (area > 0) {
    final q = (imp / area).round();
    final plausible = f.cantidad <= 0 || _distancia('$q', '${f.cantidad}') <= 1;
    if (q >= 1 &&
        q != f.cantidad &&
        plausible &&
        _cuadra(m2Of(f.ancho, f.alto, q), imp)) {
      return f.copy()..cantidad = q;
    }
  }
  final candidatos = <Fila>[];
  for (final campo in [0, 1, 2]) {
    final valor = [f.ancho, f.alto, f.cantidad][campo];
    for (final v in _variantesUnDigito(valor)) {
      final c = f.copy();
      if (campo == 0) c.ancho = v;
      if (campo == 1) c.alto = v;
      if (campo == 2) c.cantidad = v;
      if (_cuadra(c.m2, imp)) candidatos.add(c);
    }
  }
  return candidatos.length == 1 ? candidatos.first : null;
}

/// Distancia de edición (Levenshtein) entre dos textos cortos.
int _distancia(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost]
          .reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

Iterable<int> _variantesUnDigito(int n) sync* {
  final s = n.toString();
  for (var i = 0; i < s.length; i++) {
    for (var d = 0; d <= 9; d++) {
      if (s.codeUnitAt(i) == 48 + d) continue;
      if (i == 0 && d == 0) continue;
      final v = int.parse(s.replaceRange(i, i + 1, '$d'));
      if (v > 0) yield v;
    }
  }
}

class VerifResumen {
  VerifResumen(this.ok, this.mal, this.sinDato, this.totalesMal);
  final int ok;
  final int mal;
  final int sinDato;

  /// Nombres de juegos cuyo total impreso no cuadra.
  final List<String> totalesMal;

  int get filas => ok + mal + sinDato;
  bool get todoVerificado =>
      filas > 0 && mal == 0 && sinDato == 0 && totalesMal.isEmpty;
}

VerifResumen verificar(List<Juego> juegos) {
  var ok = 0, mal = 0, sin = 0;
  final totalesMal = <String>[];
  for (final j in juegos) {
    for (final f in j.filas) {
      switch (estadoFila(f)) {
        case FilaEstado.ok:
          ok++;
        case FilaEstado.mal:
          mal++;
        case FilaEstado.sinDato:
          sin++;
      }
    }
    if (totalCuadra(j) == false) totalesMal.add(j.nombre);
  }
  return VerifResumen(ok, mal, sin, totalesMal);
}
