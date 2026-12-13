import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/partida.dart';
import 'separar.dart';

/// Guarda las partidas en un archivo JSON privado de la app.
/// Escritura atómica (archivo temporal + renombrar) y copia `.bak`.
class PartidaStore extends ChangeNotifier {
  PartidaStore(this.file);

  final File file;
  final List<Partida> _items = [];
  Future<void> _pending = Future.value();

  /// Aviso para mostrar si hubo que recuperar datos de la copia.
  String? loadWarning;

  File get _bak => File('${file.path}.bak');
  File get _tmp => File('${file.path}.tmp');

  List<Partida> get partidas => List.unmodifiable(_items);

  Partida? byId(String id) {
    for (final p in _items) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> load() async {
    _items.clear();
    loadWarning = null;
    List<Partida>? datos;
    if (await file.exists()) {
      try {
        datos = _decode(await file.readAsString());
      } catch (_) {
        final ts = DateTime.now().millisecondsSinceEpoch;
        await file.rename('${file.path}.corrupto-$ts');
        loadWarning = 'El archivo de datos estaba dañado; '
            'se recuperó la última copia de seguridad.';
      }
    }
    if (datos == null && await _bak.exists()) {
      try {
        datos = _decode(await _bak.readAsString());
      } catch (_) {
        loadWarning = 'No se pudieron leer los datos guardados.';
      }
    }
    final cargadas = datos ?? const <Partida>[];
    final separadas = separarJuegos(cargadas);
    _items.addAll(separadas);
    if (separadas.length != cargadas.length) {
      // Había hojas con varias tablas: se guardan ya separadas.
      _changed();
      return;
    }
    _sort();
    notifyListeners();
  }

  void upsert(Partida p) {
    final i = _items.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      _items[i] = p;
    } else {
      _items.add(p);
    }
    _changed();
  }

  void delete(String id) {
    _items.removeWhere((e) => e.id == id);
    _changed();
  }

  void setConteo(String partidaId, String filaId, int n) {
    final p = byId(partidaId);
    if (p == null) return;
    p.conteos[filaId] = n < 0 ? 0 : n;
    _changed(sort: false);
  }

  void resetConteos(String partidaId) {
    byId(partidaId)?.conteos.clear();
    _changed(sort: false);
  }

  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        'app': 'partidas',
        'version': 1,
        'exportado': DateTime.now().toIso8601String(),
        'partidas': [for (final p in _items) p.toJson()],
      });

  /// Añade o reemplaza (por id) las partidas de una copia. Devuelve cuántas.
  /// Lanza [FormatException] si el texto no es una copia válida.
  Future<int> importJson(String texto) async {
    final List<Partida> nuevas;
    try {
      nuevas = separarJuegos(_decode(texto));
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Copia no válida: $e');
    }
    for (final p in nuevas) {
      final i = _items.indexWhere((e) => e.id == p.id);
      if (i >= 0) {
        _items[i] = p;
      } else {
        _items.add(p);
      }
    }
    _changed();
    await flush();
    return nuevas.length;
  }

  /// Espera a que terminen las escrituras pendientes.
  Future<void> flush() => _pending;

  static List<Partida> _decode(String texto) {
    final d = jsonDecode(texto);
    final List lista;
    if (d is Map && d['partidas'] is List) {
      lista = d['partidas'] as List;
    } else if (d is List) {
      lista = d;
    } else if (d is Map && d['juegos'] is List) {
      lista = [d];
    } else {
      throw const FormatException('No contiene partidas');
    }
    return [
      for (final e in lista) Partida.fromJson(Map<String, dynamic>.from(e as Map))
    ];
  }

  void _sort() => _items.sort((a, b) => b.creada.compareTo(a.creada));

  void _changed({bool sort = true}) {
    if (sort) _sort();
    notifyListeners();
    final snapshot = jsonEncode({
      'app': 'partidas',
      'version': 1,
      'partidas': [for (final p in _items) p.toJson()],
    });
    _pending = _pending.then((_) => _write(snapshot)).catchError((Object e) {
      debugPrint('Error guardando partidas: $e');
    });
  }

  Future<void> _write(String snapshot) async {
    await file.parent.create(recursive: true);
    await _tmp.writeAsString(snapshot, flush: true);
    if (await file.exists()) await file.copy(_bak.path);
    await _tmp.rename(file.path);
  }
}
