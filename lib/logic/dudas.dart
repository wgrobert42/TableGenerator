import '../models/partida.dart';
import '../ocr/ocr_types.dart';
import 'calc.dart';
import 'campo.dart';
import 'verify.dart';

/// Por debajo de esta confianza del OCR, una celda sin m² con que
/// comprobarla se marca como dudosa.
const umbralConfianza = 0.7;

/// Una celda dudosa y los valores que se proponen para ella.
class Duda {
  Duda(this.campo, this.opciones, {required this.cuadra});
  final Campo campo;

  /// 0 a 3 valores, el más probable primero. Nunca el leído.
  final List<num> opciones;

  /// Las opciones hacen cuadrar la fila con los m² de la hoja.
  final bool cuadra;
}

/// Cifras que el OCR suele confundir, en orden de preferencia.
const _confusiones = {
  '0': '869',
  '1': '74',
  '3': '8',
  '4': '1',
  '5': '63',
  '6': '580',
  '7': '1',
  '8': '360',
  '9': '08',
};

const _medidas = [Campo.ancho, Campo.alto, Campo.cantidad];

/// Celdas dudosas de una fila, con sus opciones.
///
/// - Con m² impresos que no cuadran: cada celda donde cambiar una cifra (o
///   deducir la cantidad de los m²) hace cuadrar la fila. Si nada lo
///   consigue, ancho, alto, cantidad y m² quedan dudosos.
/// - Sin m² impresos: las celdas en las que el OCR dudó (confianza baja).
/// - Con m² que cuadran no hay dudas.
Map<Campo, Duda> dudasFila(Fila f,
    {FilaOcr? ocr, List<Fila> hermanas = const []}) {
  final imp = f.m2Impreso;
  if (imp != null) {
    if (estadoFila(f) == FilaEstado.ok) return {};
    return _dudasPorM2(f, imp, hermanas);
  }
  final r = <Campo, Duda>{};
  for (final c in _medidas) {
    final conf = ocr?.confianza[c];
    if (conf == null || conf >= umbralConfianza) continue;
    r[c] = Duda(c, _parecidas(f, c, hermanas), cuadra: false);
  }
  return r;
}

Map<Campo, Duda> _dudasPorM2(Fila f, double imp, List<Fila> hermanas) {
  final r = <Campo, Duda>{};
  for (final c in _medidas) {
    final leido = _valor(f, c);
    final confusas = _variantes(leido, soloConfusiones: true).toList();
    final cuadran = <int>[
      for (final v in _variantes(leido, soloConfusiones: false))
        if (_cuadraCon(f, c, v, imp)) v,
    ];
    if (c == Campo.cantidad) {
      final area = f.ancho * f.alto / 1e6;
      if (area > 0) {
        final q = (imp / area).round();
        if (q >= 1 && q != leido && _cuadraCon(f, c, q, imp) &&
            !cuadran.contains(q)) {
          cuadran.add(q);
        }
      }
    }
    if (cuadran.isEmpty) continue;
    cuadran.sort((a, b) {
      final ca = confusas.contains(a) ? 0 : 1, cb = confusas.contains(b) ? 0 : 1;
      if (ca != cb) return ca - cb;
      return _error(f, c, a, imp).compareTo(_error(f, c, b, imp));
    });
    r[c] = Duda(c, cuadran.take(3).toList(), cuadra: true);
  }
  if (r.isNotEmpty) return r;

  // Nada cuadra cambiando una cifra: todo es sospechoso.
  for (final c in _medidas) {
    r[c] = Duda(c, _parecidas(f, c, hermanas), cuadra: false);
  }
  final calculado = _redondear(f.m2);
  r[Campo.m2] = Duda(Campo.m2,
      [if (calculado > 0 && calculado != imp) calculado], cuadra: false);
  return r;
}

/// Valores con una cifra confundida, primero los que ya aparecen en la misma
/// columna de la tabla (las medidas se repiten mucho).
List<num> _parecidas(Fila f, Campo c, List<Fila> hermanas) {
  final enColumna = {
    for (final h in hermanas)
      if (h.id != f.id) _valor(h, c)
  };
  final vs = _variantes(_valor(f, c), soloConfusiones: true).toList();
  final orden = [
    ...vs.where(enColumna.contains),
    ...vs.where((v) => !enColumna.contains(v)),
  ];
  return orden.take(3).toList();
}

int _valor(Fila f, Campo c) => switch (c) {
      Campo.ancho => f.ancho,
      Campo.alto => f.alto,
      Campo.cantidad => f.cantidad,
      Campo.m2 => throw ArgumentError('m2 no es entero'),
    };

Fila _con(Fila f, Campo c, int v) {
  final g = f.copy();
  switch (c) {
    case Campo.ancho:
      g.ancho = v;
    case Campo.alto:
      g.alto = v;
    case Campo.cantidad:
      g.cantidad = v;
    case Campo.m2:
      break;
  }
  return g;
}

double _error(Fila f, Campo c, int v, double imp) =>
    (_con(f, c, v).m2 - imp).abs();

bool _cuadraCon(Fila f, Campo c, int v, double imp) =>
    _error(f, c, v, imp) <= tolM2 + 1e-9;

/// Cambios de una cifra (sin cero delante, sin llegar a 0).
Iterable<int> _variantes(int n, {required bool soloConfusiones}) sync* {
  final s = n.toString();
  final vistos = <int>{};
  for (var i = 0; i < s.length; i++) {
    final digitos = soloConfusiones ? (_confusiones[s[i]] ?? '') : '0123456789';
    for (final d in digitos.split('')) {
      if (d == s[i] || (i == 0 && d == '0')) continue;
      final v = int.parse(s.replaceRange(i, i + 1, d));
      if (v > 0 && v != n && vistos.add(v)) yield v;
    }
  }
}

double _redondear(double v) => (v * 100).round() / 100;

/// Si la suma de m² no cuadra con el total impreso, la suma como opción.
///
/// Si todas las filas traen m² impresos y estos suman el total, el total
/// está bien leído: lo dudoso son las filas, no el total.
List<num>? opcionesTotal(Juego j) {
  if (totalCuadra(j) != false) return null;
  final t = j.totalImpreso!;
  if (j.filas.isNotEmpty && j.filas.every((f) => f.m2Impreso != null)) {
    final impresos = j.filas.fold<double>(0, (a, f) => a + f.m2Impreso!);
    // Cada m² impreso viene redondeado a 0,01.
    if ((impresos - t).abs() <= tolM2 + 0.005 * j.filas.length) return null;
  }
  return [_redondear(j.filas.fold<double>(0, (a, f) => a + f.m2))];
}

/// Celdas dudosas más totales que no cuadran.
int contarDudas(List<Juego> js, Map<String, FilaOcr> ocr) {
  var n = 0;
  for (final j in js) {
    for (final f in j.filas) {
      n += dudasFila(f, ocr: ocr[f.id], hermanas: j.filas).length;
    }
    if (opcionesTotal(j) != null) n++;
  }
  return n;
}

/// Para mostrar m² con coma.
String textoValor(num v) => v is int ? '$v' : fmt2(v.toDouble());
