import 'dart:math';

import '../logic/campo.dart';
import '../logic/verify.dart';
import '../models/partida.dart';
import 'fecha.dart';
import 'ocr_types.dart';

/// Resultado de leer una hoja: los juegos con sus filas y los datos de
/// cabecera que se hayan podido reconocer.
class ParsedSheet {
  ParsedSheet({
    required this.cliente,
    required this.partida,
    required this.fecha,
    required this.juegos,
    this.ocr = const {},
  });

  final String cliente;
  final String partida;
  final String fecha;
  final List<Juego> juegos;

  /// Caja y confianza de cada fila leída, por id de fila.
  final Map<String, FilaOcr> ocr;

  int get filas => juegos.fold(0, (a, j) => a + j.filas.length);

  /// Cuánto nos fiamos de la lectura (para elegir la orientación buena).
  double get score {
    final r = verificar(juegos);
    final totalesOk = juegos.where((j) => totalCuadra(j) == true).length;
    return r.ok * 3.0 + r.filas + totalesOk * 2.0;
  }

  Partida toPartida() =>
      Partida(cliente: cliente, partida: partida, fecha: fecha, juegos: juegos);
}

// ---------------------------------------------------------------------------
// Palabras en un marco enderezado.

class _W {
  _W(this.src, this.text, this.l, this.t, this.r, this.b, this.angle);
  final OcrWord src;
  final String text;
  final double l, t, r, b;

  /// Ángulo respecto a la orientación principal, en grados (-180, 180].
  final double angle;

  double get cx => (l + r) / 2;
  double get cy => (t + b) / 2;
  double get h => b - t;
  bool get horizontal => angle.abs() < 30;
}

class _Tok {
  _Tok(this.value, this.dec, this.x0, this.x1, this.cy, this.h,
      {required this.src, this.pendiente = false, this.digitos = 0});

  /// Palabras del OCR de las que sale (dos si se unió un decimal partido).
  final List<OcrWord> src;
  double value;
  bool dec;

  /// "131," a la espera de "56".
  bool pendiente;
  int digitos;
  double x0, x1;
  final double cy, h;
  double get cx => (x0 + x1) / 2;
  int get entero => value.round();
}

class _Col {
  _Col(this.x, this.n, this.mediana);
  final double x;
  final int n;
  final double mediana;
}

class _Tabla {
  _Tabla(this.w, this.h, this.q, this.d);
  final _Col w, h, q;
  final _Col? d;
  final filas = <Fila>[];
  double? total;
  double primeraY = double.infinity;
  double ultimaY = -double.infinity;
}

double _mediana(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

double _norm(double grados) {
  var a = grados % 360;
  if (a > 180) a -= 360;
  if (a <= -180) a += 360;
  return a;
}

/// Orientación dominante del texto (en grados).
double _anguloPrincipal(List<OcrWord> words) {
  var base = words.where((w) => w.text.trim().length >= 2).toList();
  if (base.isEmpty) base = words;
  if (base.isEmpty) return 0;
  final angs = [for (final w in base) w.angle * 180 / pi];
  var mejor = 0, mejorN = -1;
  for (var i = 0; i < angs.length; i++) {
    final n = angs.where((a) => _norm(a - angs[i]).abs() < 15).length;
    if (n > mejorN) {
      mejorN = n;
      mejor = i;
    }
  }
  // Media circular de las palabras cercanas a la dominante.
  var sx = 0.0, sy = 0.0;
  for (final a in angs) {
    if (_norm(a - angs[mejor]).abs() < 15) {
      sx += cos(a * pi / 180);
      sy += sin(a * pi / 180);
    }
  }
  return atan2(sy, sx) * 180 / pi;
}

List<_W> _enderezar(List<OcrWord> words, double grados) {
  final a = grados * pi / 180;
  final c = cos(a), s = sin(a);
  return [
    for (final w in words)
      () {
        final xs = <double>[], ys = <double>[];
        for (final p in w.corners) {
          xs.add(p.x * c + p.y * s);
          ys.add(-p.x * s + p.y * c);
        }
        return _W(w, w.text.trim(), xs.reduce(min), ys.reduce(min),
            xs.reduce(max), ys.reduce(max), _norm(w.angle * 180 / pi - grados));
      }()
  ];
}

// ---------------------------------------------------------------------------
// Números.

final _reLetras = RegExp(r'[A-Za-zÀ-ÿА-Яа-яЁё]');
final _reSeparador = RegExp(r'^[xX×хХ*]$');
final _reDecimal = RegExp(r'^[^\d]*?(\d+)\s*[,.]\s*(\d{1,2})[^\d]*$');
final _rePendiente = RegExp(r'^[^\d]*?(\d+)[,.]$');
final _reDigitos = RegExp(r'\d+');

List<_Tok> _tokens(_W w) {
  final t = w.text;
  // Palabras con letras (salvo la "x" del medio) no son números.
  final letras = t.split('').where((c) => _reLetras.hasMatch(c));
  if (letras.any((c) => !_reSeparador.hasMatch(c))) return const [];
  final dm = _reDecimal.firstMatch(t);
  if (dm != null) {
    final v = double.parse('${dm[1]}.${dm[2]!.padRight(2, '0')}');
    return [_Tok(v, true, w.l, w.r, w.cy, w.h, src: [w.src])];
  }
  final pm = _rePendiente.firstMatch(t);
  if (pm != null) {
    return [
      _Tok(double.parse(pm[1]!), false, w.l, w.r, w.cy, w.h,
          src: [w.src], pendiente: true, digitos: pm[1]!.length)
    ];
  }
  final out = <_Tok>[];
  final ancho = (w.r - w.l) / max(1, t.length);
  for (final m in _reDigitos.allMatches(t)) {
    out.add(_Tok(double.parse(m[0]!), false, w.l + m.start * ancho,
        w.l + m.end * ancho, w.cy, w.h,
        src: [w.src], digitos: m[0]!.length));
  }
  return out;
}

/// Agrupa elementos por altura (filas) con una tolerancia.
List<List<T>> _filasPorAltura<T>(
    List<T> items, double Function(T) y, double tol) {
  final orden = [...items]..sort((a, b) => y(a).compareTo(y(b)));
  final filas = <List<T>>[];
  double? media;
  for (final it in orden) {
    if (media != null && (y(it) - media).abs() <= tol) {
      filas.last.add(it);
      media = filas.last.map(y).reduce((a, b) => a + b) / filas.last.length;
    } else {
      filas.add([it]);
      media = y(it);
    }
  }
  return filas;
}

List<_Col> _columnas(List<_Tok> toks, double gap) {
  if (toks.isEmpty) return [];
  final s = [...toks]..sort((a, b) => a.cx.compareTo(b.cx));
  final grupos = <List<_Tok>>[
    [s.first]
  ];
  for (var i = 1; i < s.length; i++) {
    if (s[i].cx - s[i - 1].cx > gap) grupos.add([]);
    grupos.last.add(s[i]);
  }
  return [
    for (final g in grupos)
      _Col(g.map((t) => t.cx).reduce((a, b) => a + b) / g.length, g.length,
          _mediana([for (final t in g) t.value]))
  ];
}

_Col? _cercana(List<_Col> cols, double x, double maxDist) {
  _Col? mejor;
  var d = maxDist;
  for (final c in cols) {
    final dd = (c.x - x).abs();
    if (dd <= d) {
      d = dd;
      mejor = c;
    }
  }
  return mejor;
}

// ---------------------------------------------------------------------------

/// Reconstruye las tablas de una hoja de producción a partir de las palabras
/// leídas por el OCR (con su posición).
ParsedSheet parseSheet(List<OcrWord> words) {
  final ang = _anguloPrincipal(words);
  final ws = _enderezar(words, ang);
  final horiz = ws.where((w) => w.horizontal && w.text.isNotEmpty).toList();

  final partida = _partida(ws);
  final fecha = _fecha(horiz);

  // Tokens numéricos de palabras horizontales.
  final toks = [for (final w in horiz) ..._tokens(w)];
  final alturas = [for (final t in toks) t.h];
  final hMed = _mediana(alturas);
  if (toks.isEmpty || hMed <= 0) {
    return ParsedSheet(cliente: '', partida: partida, fecha: fecha, juegos: []);
  }

  final filas = _filasPorAltura<_Tok>(toks, (t) => t.cy, 0.6 * hMed);
  for (final f in filas) {
    _unirDecimales(f, hMed);
  }

  bool candidata(List<_Tok> f) =>
      f.where((t) => !t.dec).length >= 2 && f.length >= 3;
  final datos = filas.where(candidata).toList();
  if (datos.isEmpty) {
    return ParsedSheet(cliente: '', partida: partida, fecha: fecha, juegos: []);
  }

  final gap = 1.5 * hMed;
  // Columnas de m² (decimales). Los enteros que caen en ellas son m² sin coma.
  final decCols = _columnas([
    for (final f in datos) ...f.where((t) => t.dec)
  ], gap);
  for (final f in datos) {
    for (final t in f) {
      if (!t.dec && _cercana(decCols, t.cx, gap) != null && t.digitos >= 2) {
        t
          ..dec = true
          ..value = t.value / 100;
      }
    }
  }
  final intCols = _columnas([
    for (final f in datos) ...f.where((t) => !t.dec)
  ], gap);

  final tablas = _agruparTablas(intCols, decCols);
  if (tablas.isEmpty) {
    return ParsedSheet(cliente: '', partida: partida, fecha: fecha, juegos: []);
  }

  final maxDist = 2 * hMed;
  final ocr = <String, FilaOcr>{};
  for (final f in filas) {
    final esDato = candidata(f);
    final porCol = <_Col, _Tok>{};
    for (final t in f) {
      final c = _cercana(t.dec ? decCols : intCols, t.cx, maxDist);
      if (c == null) continue;
      final prev = porCol[c];
      if (prev == null || (t.cx - c.x).abs() < (prev.cx - c.x).abs()) {
        porCol[c] = t;
      }
    }
    final y = f.map((t) => t.cy).reduce((a, b) => a + b) / f.length;
    for (final tb in tablas) {
      final w = porCol[tb.w], h = porCol[tb.h], q = porCol[tb.q];
      final d = tb.d == null ? null : porCol[tb.d!];
      final n = [w, h, q, d].where((e) => e != null).length;
      if (n < 2 || (w == null && h == null)) continue;
      // Fuera de las filas con datos completos solo cuenta ancho + alto
      // (fila a la que el OCR le perdió la cantidad).
      if (!esDato && (w == null || h == null)) continue;
      final fila = Fila(
        ancho: w?.entero ?? 0,
        alto: h?.entero ?? 0,
        cantidad: q?.entero ?? 0,
        m2Impreso: d?.value,
      );
      tb.filas.add(fila);
      ocr[fila.id] = _filaOcr(
          {Campo.ancho: w, Campo.alto: h, Campo.cantidad: q, Campo.m2: d});
      tb.primeraY = min(tb.primeraY, y);
      tb.ultimaY = max(tb.ultimaY, y);
    }
  }
  tablas.removeWhere((t) => t.filas.isEmpty);

  // Totales: el decimal justo debajo de la última fila.
  final paso = _pasoFilas(datos, hMed);
  for (final tb in tablas) {
    final xMin = tb.d?.x ?? tb.w.x;
    final xMax = tb.d?.x ?? tb.q.x + 6 * hMed;
    _Tok? mejor;
    for (final f in filas) {
      for (final t in f) {
        if (t.cy <= tb.ultimaY + 0.3 * hMed) continue;
        if (t.cy > tb.ultimaY + 4 * paso) continue;
        final enX = tb.d != null
            ? (t.cx - tb.d!.x).abs() < 2.5 * hMed
            : t.cx > xMin - 2 * hMed && t.cx < xMax;
        if (!enX) continue;
        final esTotal = t.dec || (tb.d != null && t.digitos >= 3);
        if (!esTotal) continue;
        if (mejor == null || t.cy < mejor.cy) mejor = t;
      }
    }
    if (mejor != null) {
      tb.total = mejor.dec ? mejor.value : mejor.value / 100;
    }
  }

  // Títulos de los juegos y cliente.
  final lineas = _lineas(horiz);
  final juegos = <Juego>[];
  var topY = double.infinity;
  for (final tb in tablas) {
    final xIzq = tb.w.x - 3 * hMed;
    final xDer = (tb.d?.x ?? tb.q.x) + 3 * hMed;
    _Segmento? titulo;
    for (final s in lineas.expand((l) => l.segmentos)) {
      if (s.cy >= tb.primeraY - 0.5 * hMed) continue;
      if (s.cx < xIzq || s.cx > xDer) continue;
      if (!_reTitulo.hasMatch(s.texto) || _reCabecera.hasMatch(s.texto)) {
        continue;
      }
      if (titulo == null || s.cy > titulo.cy) titulo = s;
    }
    topY = min(topY, titulo?.cy ?? tb.primeraY - 2 * paso);
    juegos.add(Juego(
      nombre: titulo?.texto ?? '',
      filas: tb.filas,
      totalImpreso: tb.total,
    ));
  }

  final filasFinales = {for (final j in juegos) ...j.filas.map((f) => f.id)};
  ocr.removeWhere((id, _) => !filasFinales.contains(id));
  return ParsedSheet(
    cliente: _cliente(lineas, topY, hMed),
    partida: partida,
    fecha: fecha,
    juegos: juegos,
    ocr: ocr,
  );
}

/// Caja de la fila (en la foto, sin enderezar) y confianza de cada celda.
FilaOcr _filaOcr(Map<Campo, _Tok?> celdas) {
  final pts = [
    for (final t in celdas.values)
      if (t != null)
        for (final w in t.src) ...w.corners
  ];
  final xs = pts.map((p) => p.x), ys = pts.map((p) => p.y);
  final l = xs.reduce(min), t = ys.reduce(min);
  final caja = Rectangle(l, t, xs.reduce(max) - l, ys.reduce(max) - t);
  final confianza = <Campo, double>{};
  celdas.forEach((campo, tok) {
    final cs = [
      for (final w in tok?.src ?? const <OcrWord>[])
        if (w.confidence != null) w.confidence!
    ];
    if (cs.isNotEmpty) confianza[campo] = cs.reduce(min);
  });
  return FilaOcr(caja, confianza);
}

/// "131," + "56" → 131,56.
void _unirDecimales(List<_Tok> fila, double hMed) {
  fila.sort((a, b) => a.cx.compareTo(b.cx));
  for (var i = 0; i < fila.length; i++) {
    final t = fila[i];
    if (!t.pendiente) continue;
    if (i + 1 < fila.length) {
      final n = fila[i + 1];
      if (!n.dec && n.digitos <= 2 && n.x0 - t.x1 < 1.5 * hMed) {
        t
          ..value = double.parse('${t.entero}.${n.entero.toString().padLeft(2, '0')}')
          ..dec = true
          ..x1 = n.x1
          ..src.addAll(n.src);
        fila.removeAt(i + 1);
      }
    }
    t.pendiente = false;
  }
}

double _pasoFilas(List<List<_Tok>> datos, double hMed) {
  final ys = [
    for (final f in datos) f.map((t) => t.cy).reduce((a, b) => a + b) / f.length
  ]..sort();
  final difs = [for (var i = 1; i < ys.length; i++) ys[i] - ys[i - 1]];
  final m = _mediana(difs);
  return m > 0 ? m : 2 * hMed;
}

/// Junta columnas en juegos: cada columna de m² se lleva las tres columnas
/// de enteros que tiene a su izquierda (ancho, alto, cantidad). Lo que sobra
/// se agrupa de tres en tres empezando por dos columnas de medidas.
List<_Tabla> _agruparTablas(List<_Col> todas, List<_Col> decs) {
  // Columnas con muchos menos datos que sus vecinas son ruido (números
  // sueltos, trazos de bolígrafo leídos como números).
  final ints = [
    for (var i = 0; i < todas.length; i++)
      if (!_columnaSuelta(todas, i)) todas[i]
  ];
  final usadas = <_Col>{};
  final tablas = <_Tabla>[];
  bool medida(_Col c) => c.mediana >= 100;
  for (final d in decs) {
    final izq = ints.where((c) => c.x < d.x && !usadas.contains(c)).toList();
    if (izq.length < 3) continue;
    final t = izq.sublist(izq.length - 3);
    if (!medida(t[0]) || !medida(t[1])) continue;
    usadas.addAll(t);
    tablas.add(_Tabla(t[0], t[1], t[2], d));
  }
  final resto = ints.where((c) => !usadas.contains(c)).toList();
  var i = 0;
  while (i + 2 < resto.length) {
    if (medida(resto[i]) && medida(resto[i + 1])) {
      tablas.add(_Tabla(resto[i], resto[i + 1], resto[i + 2], null));
      i += 3;
    } else {
      i++;
    }
  }
  tablas.sort((a, b) => a.w.x.compareTo(b.w.x));
  return tablas;
}

bool _columnaSuelta(List<_Col> cols, int i) {
  final vecinas = [
    if (i > 0) cols[i - 1].n,
    if (i + 1 < cols.length) cols[i + 1].n,
  ];
  if (vecinas.isEmpty) return false;
  return cols[i].n < 0.34 * vecinas.reduce(min);
}

// ---------------------------------------------------------------------------
// Texto: líneas, títulos, partida, fecha y cliente.

final _reTitulo = RegExp(r'^\d{1,3}\s+[A-Za-zÀ-ÿА-Яа-яЁё]{2,}');
final _reCabecera =
    RegExp(r'razmer|soni|part[il1]ya|list', caseSensitive: false);

class _Segmento {
  _Segmento(this.palabras);
  final List<_W> palabras;
  String get texto => palabras.map((w) => w.text).join(' ');
  double get cx => (palabras.first.l + palabras.last.r) / 2;
  double get cy =>
      palabras.map((w) => w.cy).reduce((a, b) => a + b) / palabras.length;
}

class _Linea {
  _Linea(this.palabras, this.segmentos);
  final List<_W> palabras;
  final List<_Segmento> segmentos;
  String get texto => palabras.map((w) => w.text).join(' ');
  double get cy =>
      palabras.map((w) => w.cy).reduce((a, b) => a + b) / palabras.length;
}

List<_Linea> _lineas(List<_W> horiz) {
  if (horiz.isEmpty) return [];
  final hMed = _mediana([for (final w in horiz) w.h]);
  return [
    for (final l in _filasPorAltura<_W>(horiz, (w) => w.cy, 0.5 * hMed))
      () {
        l.sort((a, b) => a.l.compareTo(b.l));
        final segs = <_Segmento>[
          _Segmento([l.first])
        ];
        for (var i = 1; i < l.length; i++) {
          final hh = max(l[i].h, l[i - 1].h);
          if (l[i].l - l[i - 1].r > 2.5 * hh) segs.add(_Segmento([]));
          segs.last.palabras.add(l[i]);
        }
        return _Linea(l, segs);
      }()
  ];
}

final _rePartiya = RegExp(r'^(\d*)p[a-z]rt[a-z]{1,2}a$');
final _reList = RegExp(r'^(\d+)[-–]?l[il1|]st$');

String _limpio(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\-–|]'), '');

/// «N Partiya» (y «20-list» si aparece), esté la etiqueta como esté girada.
String _partida(List<_W> ws) {
  String? texto;
  for (final w in ws) {
    final m = _rePartiya.firstMatch(_limpio(w.text));
    if (m == null) continue;
    var n = m[1]!;
    if (n.isEmpty) {
      // Número justo antes, en la dirección de lectura de la etiqueta.
      final a = w.src.angle;
      final u = Point(cos(a), sin(a));
      final c = w.src.center;
      double? mejor;
      for (final v in ws) {
        if (!RegExp(r'^\d{1,3}$').hasMatch(v.text)) continue;
        // Misma orientación que la etiqueta (descarta números sueltos).
        if (_norm((v.src.angle - a) * 180 / pi).abs() > 30) continue;
        final d = v.src.center - c;
        final along = d.x * u.x + d.y * u.y;
        final perp = (d.x * u.y - d.y * u.x).abs();
        final lim = w.src.length / 2 + v.src.length / 2 + 2 * w.src.height;
        if (-along > w.src.length / 2 - 0.2 * w.src.height &&
            -along < lim &&
            perp < 0.7 * w.src.height) {
          if (mejor == null || -along < mejor) {
            mejor = -along;
            n = v.text;
          }
        }
      }
    }
    texto = n.isEmpty ? 'Partiya' : '$n Partiya';
    break;
  }
  if (texto == null) return '';
  for (final w in ws) {
    final m = _reList.firstMatch(_limpio(w.text));
    if (m != null) return '$texto ${m[1]}-list';
  }
  return texto;
}

String _fecha(List<_W> horiz) {
  final orden = [...horiz]..sort((a, b) => a.cy.compareTo(b.cy));
  for (final w in orden) {
    final f = parseFecha(w.text);
    if (f != null) return f;
  }
  // «11.» y «дек» separados.
  for (final w in orden) {
    if (!RegExp(r'^\d{1,2}[.,]$').hasMatch(w.text)) continue;
    for (final v in orden) {
      if (v == w || (v.cy - w.cy).abs() > w.h * 0.6) continue;
      if (v.l < w.r || v.l - w.r > 1.5 * w.h) continue;
      final f = parseFecha('${w.text}${v.text}');
      if (f != null) return f;
    }
  }
  return '';
}

/// Texto escrito encima de los juegos (p. ej. «Azizhon Tripleks»).
String _cliente(List<_Linea> lineas, double topY, double hMed) {
  _Linea? mejor;
  for (final l in lineas) {
    if (l.cy >= topY - 0.5 * hMed) continue;
    final t = l.texto;
    if (_reCabecera.hasMatch(t) || parseFecha(t) != null) continue;
    final letras = t.split('').where((c) => _reLetras.hasMatch(c)).length;
    final total = t.replaceAll(' ', '').length;
    if (letras < 4 || letras < 0.6 * total) continue;
    if (mejor == null || l.cy > mejor.cy) mejor = l;
  }
  return mejor?.texto ?? '';
}
